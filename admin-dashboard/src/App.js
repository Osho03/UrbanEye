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
  const [mobileNavOpen, setMobileNavOpen] = useState(false);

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
    setMobileNavOpen(false);
  };

  const closeMobileNav = () => setMobileNavOpen(false);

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
                <header className="mobile-topbar">
                  <div className="mobile-brand">
                    <span className="brand-mark">U</span>
                    <span className="brand-name">
                      UrbanEye
                      <span className="brand-sub">City Operations</span>
                    </span>
                  </div>
                  <button
                    type="button"
                    className="mobile-menu-btn"
                    onClick={() => setMobileNavOpen((prev) => !prev)}
                    aria-label="Toggle navigation menu"
                    aria-expanded={mobileNavOpen}
                  >
                    {mobileNavOpen ? (
                      <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round">
                        <line x1="18" y1="6" x2="6" y2="18" />
                        <line x1="6" y1="6" x2="18" y2="18" />
                      </svg>
                    ) : (
                      <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round">
                        <line x1="3" y1="6" x2="21" y2="6" />
                        <line x1="3" y1="12" x2="21" y2="12" />
                        <line x1="3" y1="18" x2="21" y2="18" />
                      </svg>
                    )}
                  </button>
                </header>

                {mobileNavOpen && (
                  <div
                    className="sidebar-backdrop"
                    onClick={closeMobileNav}
                    aria-hidden="true"
                  />
                )}

                <nav className={`sidebar ${mobileNavOpen ? "open" : ""}`}>
                  <div className="brand">
                    <span className="brand-mark">U</span>
                    <span className="brand-name">
                      UrbanEye
                      <span className="brand-sub">City Operations</span>
                    </span>
                  </div>
                  <NavLink to="/dashboard" className="nav-link" onClick={closeMobileNav}>
                    <svg className="nav-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                      <rect x="3" y="3" width="7" height="9" rx="1.5" />
                      <rect x="14" y="3" width="7" height="5" rx="1.5" />
                      <rect x="14" y="12" width="7" height="9" rx="1.5" />
                      <rect x="3" y="16" width="7" height="5" rx="1.5" />
                    </svg>
                    <span>Dashboard</span>
                  </NavLink>
                  <NavLink to="/review" className="nav-link" onClick={closeMobileNav}>
                    <svg className="nav-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                      <path d="M12 2a4 4 0 0 1 4 4v2a4 4 0 0 1-8 0V6a4 4 0 0 1 4-4z" />
                      <path d="M16 14h2a4 4 0 0 1 4 4v2H2v-2a4 4 0 0 1 4-4h2" />
                      <circle cx="12" cy="17" r="2" />
                    </svg>
                    <span>AI Review Queue</span>
                  </NavLink>
                  <NavLink to="/issues" className="nav-link" onClick={closeMobileNav}>
                    <svg className="nav-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                      <path d="M9 5H7a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V7a2 2 0 0 0-2-2h-2" />
                      <rect x="9" y="3" width="6" height="4" rx="1" />
                      <path d="M9 12h6" />
                      <path d="M9 16h6" />
                    </svg>
                    <span>Issue Management</span>
                  </NavLink>
                  <NavLink to="/map" className="nav-link" onClick={closeMobileNav}>
                    <svg className="nav-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                      <polygon points="3 6 9 3 15 6 21 3 21 18 15 21 9 18 3 21" />
                      <line x1="9" y1="3" x2="9" y2="18" />
                      <line x1="15" y1="6" x2="15" y2="21" />
                    </svg>
                    <span>Map View</span>
                  </NavLink>
                  <button onClick={handleLogout} className="logout-btn">
                    <svg className="nav-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                      <path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4" />
                      <polyline points="16 17 21 12 16 7" />
                      <line x1="21" y1="12" x2="9" y2="12" />
                    </svg>
                    <span>Logout</span>
                  </button>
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
