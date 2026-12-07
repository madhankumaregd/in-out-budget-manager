import React from 'react';
import ReactDOM from 'react-dom/client';
import App from './App';
import './index.css';
import { AuthProvider } from './contexts/AuthContext';

const savedScale = localStorage.getItem('in_out_text_scale');
if (savedScale && ['0.9', '1', '1.15', '1.25'].includes(savedScale)) {
  document.documentElement.style.fontSize = `${Math.round(16 * parseFloat(savedScale) * 10) / 10}px`;
}

ReactDOM.createRoot(document.getElementById('root')).render(
  <React.StrictMode>
    <AuthProvider>
      <App />
    </AuthProvider>
  </React.StrictMode>
);