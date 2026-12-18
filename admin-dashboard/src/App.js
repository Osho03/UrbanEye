import { BrowserRouter as Router, Routes, Route, Navigate, NavLink } from "react-router-dom";
import { useState, useEffect } from "react";
import "./App.css";

import Login from "./components/Login";
import Dashboard from "./components/Dashboard";
import IssueList from "./components/IssueList";
import IssueDetail from "./components/IssueDetail";
import MapView from "./components/MapView";
import ReviewQueue from "./components/ReviewQueue";

function App() {
  const [isAuthenticated, setIsAuthenticated] = useState(
    !!localStorage.getItem("adminToken")
  );

  useEffect(() => {
    setIsAuthenticated(!!localStorage.getItem("adminToken"));
  }, []);

  const handleLogin = (token) => {
    localStorage.setItem("adminToken", token);
    setIsAuthenticated(true);
  };

  const handleLogout = () => {
    localStorage.removeItem("adminToken");
    setIsAuthenticated(false);
  };

  const ProtectedRoute = ({ children }) => {
    if (!isAuthenticated) {
      return <Navigate to="/login" replace />;
    }
    return children;
  };

  return (
    <Router>
      <Routes>
        <Route
          path="/login"
          element={
            isAuthenticated ? (
              <Navigate to="/dashboard" replace />
            ) : (
              <Login onLogin={handleLogin} />
            )
          }
        />

        <Route
          path="/*"
          element={
            <ProtectedRoute>
              <div className="admin-container">
                <nav className="sidebar">
                  <div className="brand">
                    <span className="brand-mark">U</span>
                    <span className="brand-name">
                      UrbanEye
                      <span className="brand-sub">City Operations</span>
                    </span>
                  </div>
                  <NavLink to="/dashboard" className="nav-link">Dashboard</NavLink>
                  <NavLink to="/review" className="nav-link">AI Review Queue</NavLink>
                  <NavLink to="/issues" className="nav-link">Issue Management</NavLink>
                  <NavLink to="/map" className="nav-link">Map View</NavLink>
                  <button onClick={handleLogout} className="logout-btn">Logout</button>
                </nav>
                <div className="main-content">
                  <Routes>
                    <Route path="/dashboard" element={<Dashboard />} />
                    <Route path="/review" element={<ReviewQueue />} />
                    <Route path="/issues" element={<IssueList />} />
                    <Route path="/issues/:id" element={<IssueDetail />} />
                    <Route path="/map" element={<MapView />} />
                    <Route path="/" element={<Navigate to="/dashboard" replace />} />
                  </Routes>
                </div>
              </div>
            </ProtectedRoute>
          }
        />
      </Routes>
    </Router>
  );
}

export default App;
