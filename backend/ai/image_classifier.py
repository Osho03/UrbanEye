"""
UrbanEye image classifier inference.

Primary path:   civic_classifier.onnx via onnxruntime  -> no TensorFlow, low RAM,
                fits free hosting (Render 512MB). Same engine as the YOLO detector.
Fallback path:  the legacy fine-tuned MobileNetV2 .h5 via TensorFlow, used only
                when the ONNX file is missing AND TensorFlow is installed.

Drop civic_classifier.onnx next to this module to enable the ONNX path (convert
the .h5 once with ml_training/convert_classifier_h5_to_onnx.py). Both backends
return the same dict contract, so the report pipeline treats them identically.

Training (offline): ai/train_model.py, ai/auto_retrain.py (fine-tune MobileNetV2).
"""

try:
    import cv2
    import numpy as np
    CV2_AVAILABLE = True
except ImportError:
    CV2_AVAILABLE = False

try:
    import onnxruntime as _ort
    ORT_AVAILABLE = True
except ImportError:
    ORT_AVAILABLE = False

import json
import os

_HERE = os.path.dirname(os.path.abspath(__file__))
LABELS_PATH = os.path.join(_HERE, "labels.json")
ONNX_MODEL_PATH = os.path.join(_HERE, "civic_classifier.onnx")
TRAINED_MODEL_PATH = os.path.join(_HERE, "urbaneye_finetuned_model.h5")

# Load labels. Keys are "0".."5"; order is the alphabetical order this
# classifier was trained/exported with (matches ai/auto_retrain.CLASSES).
with open(LABELS_PATH) as f:
    LABELS = json.load(f)
LABEL_ORDER = [LABELS[str(i)] for i in range(len(LABELS))]

CONFIDENCE_THRESHOLD = 0.60  # 60% minimum before asserting a class

model = None              # legacy TensorFlow model cache
_onnx_session = None      # onnxruntime session cache
USING_FINETUNED = os.path.exists(TRAINED_MODEL_PATH)


def _onnx_ready():
    return ORT_AVAILABLE and CV2_AVAILABLE and os.path.exists(ONNX_MODEL_PATH)


def _get_onnx_session():
    global _onnx_session
    if _onnx_session is None:
        _onnx_session = _ort.InferenceSession(
            ONNX_MODEL_PATH, providers=["CPUExecutionProvider"])
    return _onnx_session


def _load_image_batch(image_path):
    """Read + prep one image as RGB float32 [0,1], NHWC batch of 1.

    [0,1] (not [-1,1]) matches how the MobileNetV2 base was trained in
    ai/auto_retrain.py and ai/train_model.py, so training and inference agree.
    """
    img = cv2.imread(image_path)
    if img is None:
        return None
    img = cv2.resize(img, (224, 224))
    img = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
    img = (img / 255.0).astype(np.float32)
    return np.expand_dims(img, axis=0)


def _softmax(x):
    x = x - np.max(x)
    e = np.exp(x)
    return e / np.sum(e)


def _run_onnx(batch):
    sess = _get_onnx_session()
    inp = sess.get_inputs()[0]
    shape = inp.shape  # e.g. ['batch',224,224,3] (NHWC) or ['batch',3,224,224]
    ch_first = len(shape) == 4 and isinstance(shape[1], int) and shape[1] == 3
    x = np.transpose(batch, (0, 3, 1, 2)) if ch_first else batch
    out = sess.run(None, {inp.name: x})[0]
    preds = np.asarray(out, dtype=np.float32).reshape(-1)
    if preds.size == 0:
        raise ValueError("empty ONNX output")
    # Convert logits -> probabilities when they don't already look like probs.
    if preds.min() < 0 or abs(float(preds.sum()) - 1.0) > 0.05:
        preds = _softmax(preds)
    return preds


def _run_tf(batch):
    global model
    from tensorflow.keras.models import load_model  # lazy; only if this path used
    if model is None:
        model = load_model(TRAINED_MODEL_PATH)
    return np.asarray(model.predict(batch, verbose=0), dtype=np.float32).reshape(-1)


def _build_result(preds):
    idx = int(np.argmax(preds))
    confidence = float(preds[idx])
    label = LABEL_ORDER[idx] if idx < len(LABEL_ORDER) else "unknown"

    if confidence < CONFIDENCE_THRESHOLD:
        top = np.argsort(preds)[-3:][::-1]
        suggestions = [
            {"type": LABEL_ORDER[i], "confidence": round(float(preds[i]) * 100, 1)}
            for i in top if i < len(LABEL_ORDER)
        ]
        print(f"[image_classifier] low confidence ({confidence:.2%}) -> {label}")
        return {
            "status": "uncertain",
            "primary_guess": label,
            "confidence": round(confidence * 100, 1),
            "requires_confirmation": True,
            "explanation": (f"Confidence ({confidence:.0%}) is below threshold "
                            f"({CONFIDENCE_THRESHOLD:.0%}). Human confirmation requested."),
            "suggestions": suggestions,
        }

    print(f"[image_classifier] {label} ({confidence:.2f})")
    return {
        "status": "confident",
        "detected_type": label,
        "confidence": round(confidence * 100, 1),
        "requires_confirmation": False,
    }


def classify_issue(image_path):
    """Classify a civic-issue photo. Never raises.

    Prefers ONNX (no TensorFlow). Falls back to the .h5 only when ONNX is
    absent and TensorFlow is available. Returns {"detected_type": "unknown"}
    when no model is usable, so callers can safely ignore the result.
    """
    if not CV2_AVAILABLE:
        return {"status": "confident", "detected_type": "unknown",
                "confidence": 0.0, "requires_confirmation": False}

    try:
        batch = _load_image_batch(image_path)
    except Exception as e:
        print(f"[image_classifier] image read error: {e}")
        return {"status": "error", "message": str(e)}
    if batch is None:
        return {"status": "error", "message": f"could not read {image_path}"}

    preds = None
    if _onnx_ready():
        try:
            preds = _run_onnx(batch)
        except Exception as e:
            print(f"[image_classifier] ONNX error: {e}")

    if preds is None and os.path.exists(TRAINED_MODEL_PATH):
        try:
            preds = _run_tf(batch)
        except Exception as e:
            print(f"[image_classifier] TensorFlow unavailable: {e}")

    if preds is None:
        return {"status": "confident", "detected_type": "unknown",
                "confidence": 0.0, "requires_confirmation": False}

    return _build_result(preds)
