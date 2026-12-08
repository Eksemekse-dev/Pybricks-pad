import React, { useState } from 'react';
import { PadControl } from '../types/pad';
import { generatePybricksProgram } from '../utils/codeGenerator';
import { X, Copy, Check, Download, Terminal } from 'lucide-react';

interface CodeModalProps {
  controls: PadControl[];
  onClose: () => void;
}

export const CodeModal: React.FC<CodeModalProps> = ({ controls, onClose }) => {
  const [copied, setCopied] = useState(false);
  const code = generatePybricksProgram(controls);

  const handleCopy = async () => {
    await navigator.clipboard.writeText(code);
    setCopied(true);
    setTimeout(() => setCopied(false), 1800);
  };

  const handleDownload = () => {
    const blob = new Blob([code], { type: 'text/x-python' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'phonepad_program.py';
    a.click();
    URL.revokeObjectURL(url);
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 backdrop-blur-sm p-4">
      <div className="w-full max-w-2xl rounded-2xl bg-slate-900 border border-slate-700/80 shadow-2xl overflow-hidden flex flex-col max-h-[85vh]">
        <div className="flex items-center justify-between px-5 py-4 border-b border-slate-800">
          <div className="flex items-center gap-2.5">
            <div className="w-8 h-8 rounded-lg bg-emerald-500/15 border border-emerald-500/30 flex items-center justify-center text-emerald-400">
              <Terminal className="w-4 h-4" />
            </div>
            <div>
              <h2 className="text-base font-bold text-slate-100">Kod Pybricks (MicroPython)</h2>
              <p className="text-xs text-slate-400">
                Wklej w code.pybricks.com i wgraj na hub z firmware PhonePad
              </p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="p-1.5 rounded-lg text-slate-400 hover:text-white hover:bg-slate-800 transition-colors"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <div className="flex-1 overflow-auto p-5 bg-slate-950/80">
          <pre className="text-xs sm:text-sm font-mono text-emerald-300/95 leading-relaxed whitespace-pre">
            {code}
          </pre>
        </div>

        <div className="flex items-center justify-between px-5 py-3.5 border-t border-slate-800 bg-slate-900">
          <span className="text-xs text-slate-400">
            Wygenerowano dla {controls.length} {controls.length === 1 ? 'elementu' : 'elementów'}
          </span>
          <div className="flex items-center gap-2">
            <button
              onClick={handleDownload}
              className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-slate-800 hover:bg-slate-700 text-slate-200 text-xs font-semibold transition-colors"
            >
              <Download className="w-3.5 h-3.5" />
              Pobierz .py
            </button>
            <button
              onClick={handleCopy}
              className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-blue-600 hover:bg-blue-500 text-white text-xs font-semibold shadow-lg shadow-blue-500/20 transition-colors"
            >
              {copied ? <Check className="w-3.5 h-3.5" /> : <Copy className="w-3.5 h-3.5" />}
              {copied ? 'Skopiowano!' : 'Kopiuj kod'}
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};
