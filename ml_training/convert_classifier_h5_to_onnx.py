"""Convert the retrained MobileNetV2 classifier (.h5) to ONNX.

Run ONCE in Colab (or any env with TensorFlow + tf2onnx). The backend then
loads civic_classifier.onnx with onnxruntime only - no TensorFlow at runtime,
low RAM, fits free hosting.

Steps in Colab:
    !pip install -q tf2onnx
    # upload urbaneye_finetuned_model.h5 (from backend/ai/) via the file panel
    !python convert_classifier_h5_to_onnx.py --h5 urbaneye_finetuned_model.h5 --out civic_classifier.onnx
    from google.colab import files; files.download("civic_classifier.onnx")

Then drop civic_classifier.onnx into backend/ai/ next to labels.json.
"""

import argparse
import os


def main():
    ap = argparse.ArgumentParser(description="Convert .h5 classifier to ONNX")
    ap.add_argument("--h5", default="urbaneye_finetuned_model.h5")
    ap.add_argument("--out", default="civic_classifier.onnx")
    ap.add_argument("--opset", type=int, default=13)
    args = ap.parse_args()

    import tensorflow as tf
    import tf2onnx

    model = tf.keras.models.load_model(args.h5)
    # Keras MobileNetV2 export: NHWC (None, 224, 224, 3), float32 in [0,1].
    spec = (tf.TensorSpec((None, 224, 224, 3), tf.float32, name="input"),)
    tf2onnx.convert.from_keras(
        model, input_signature=spec, opset=args.opset, output_path=args.out)

    size_mb = os.path.getsize(args.out) / 1e6
    print(f"Wrote {args.out} ({size_mb:.1f} MB)")
    print("Copy it to backend/ai/civic_classifier.onnx")


if __name__ == "__main__":
    main()
