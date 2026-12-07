import React from "react";
import ReactDOM from "react-dom/client";
import App from "./App";
import "./styles/app.css";
import { applyEchoTheme, MIDNIGHT_OUROBOROS_THEME } from "./theme/themeEngine";

// Apply default declarative semantic theme tokens before first paint.
applyEchoTheme(MIDNIGHT_OUROBOROS_THEME);

const rootEl = document.getElementById("root");
if (rootEl) {
  ReactDOM.createRoot(rootEl).render(
    <React.StrictMode>
      <App />
    </React.StrictMode>
  );
}
