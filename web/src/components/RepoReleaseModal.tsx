import React, { useEffect, useState } from 'react';
import { X, Download, GitBranch, ExternalLink, Package, CheckCircle2, Loader2 } from 'lucide-react';

interface ReleaseAsset {
  id: number;
  name: string;
  size: number;
  browser_download_url: string;
}

interface RepoReleaseModalProps {
  onClose: () => void;
}

const REPO = 'Eksemekse-dev/Pybricks-pad';

export const RepoReleaseModal: React.FC<RepoReleaseModalProps> = ({ onClose }) => {
  const [assets, setAssets] = useState<ReleaseAsset[]>([]);
  const [branches, setBranches] = useState<string[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let active = true;
    async function load() {
      try {
        const [relRes, brRes] = await Promise.all([
          fetch(`https://api.github.com/repos/${REPO}/releases/tags/latest-build`),
          fetch(`https://api.github.com/repos/${REPO}/branches`),
        ]);
        if (relRes.ok) {
          const relData = await relRes.json();
          if (active && Array.isArray(relData.assets)) {
            setAssets(relData.assets);
          }
        }
        if (brRes.ok) {
          const brData = await brRes.json();
          if (active && Array.isArray(brData)) {
            setBranches(brData.map((b: { name: string }) => b.name));
          }
        }
      } catch (err) {
        if (active) setError('Nie udało się pobrać informacji z GitHub.');
      } finally {
        if (active) setLoading(false);
      }
    }
    load();
    return () => {
      active = false;
    };
  }, []);

  const formatSize = (bytes: number) => {
    if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(0)} KB`;
    return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 backdrop-blur-sm p-4">
      <div className="w-full max-w-xl rounded-2xl bg-slate-900 border border-slate-700/80 shadow-2xl overflow-hidden flex flex-col max-h-[85vh]">
        <div className="flex items-center justify-between px-5 py-4 border-b border-slate-800">
          <div className="flex items-center gap-2.5">
            <div className="w-8 h-8 rounded-lg bg-purple-500/15 border border-purple-500/30 flex items-center justify-center text-purple-400">
              <Package className="w-4 h-4" />
            </div>
            <div>
              <h2 className="text-base font-bold text-slate-100">Firmware & Repozytorium GitHub</h2>
              <p className="text-xs text-slate-400">{REPO}</p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="p-1.5 rounded-lg text-slate-400 hover:text-white hover:bg-slate-800 transition-colors"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <div className="p-5 space-y-5 overflow-y-auto flex-1">
          {/* Branches info */}
          <div className="p-3.5 rounded-xl bg-slate-950 border border-slate-800">
            <div className="flex items-center justify-between mb-2">
              <span className="text-xs font-semibold uppercase tracking-wider text-slate-400 flex items-center gap-1.5">
                <GitBranch className="w-3.5 h-3.5 text-purple-400" />
                Gałęzie w repozytorium
              </span>
              <a
                href={`https://github.com/${REPO}`}
                target="_blank"
                rel="noreferrer"
                className="text-xs text-blue-400 hover:underline inline-flex items-center gap-1"
              >
                Otwórz GitHub
                <ExternalLink className="w-3 h-3" />
              </a>
            </div>
            <div className="flex flex-wrap gap-2">
              {branches.length > 0 ? (
                branches.map((b) => (
                  <span
                    key={b}
                    className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-mono border ${
                      b === 'phonepad-dev'
                        ? 'bg-emerald-500/15 border-emerald-500/40 text-emerald-300'
                        : 'bg-slate-900 border-slate-700 text-slate-300'
                    }`}
                  >
                    {b === 'phonepad-dev' && <CheckCircle2 className="w-3 h-3" />}
                    {b}
                  </span>
                ))
              ) : (
                <span className="text-xs text-slate-500">Ładowanie gałęzi...</span>
              )}
            </div>
          </div>

          {/* Firmware & IPA downloads */}
          <div>
            <h3 className="text-xs font-semibold uppercase tracking-wider text-slate-400 mb-2">
              Najnowszy build (tag: latest-build)
            </h3>

            {loading ? (
              <div className="py-8 flex items-center justify-center gap-2 text-xs text-slate-400">
                <Loader2 className="w-4 h-4 animate-spin" />
                Pobieranie listy plików z GitHub Releases...
              </div>
            ) : error ? (
              <div className="p-3 rounded-xl bg-red-500/10 border border-red-500/30 text-xs text-red-300">
                {error}
              </div>
            ) : assets.length === 0 ? (
              <div className="p-4 rounded-xl bg-slate-950 border border-slate-800 text-xs text-slate-400">
                Brak plików w release latest-build. Sprawdź GitHub Actions w repozytorium.
              </div>
            ) : (
              <div className="space-y-2">
                {assets.map((asset) => (
                  <a
                    key={asset.id}
                    href={asset.browser_download_url}
                    target="_blank"
                    rel="noreferrer"
                    className="flex items-center justify-between p-3 rounded-xl bg-slate-950 hover:bg-slate-800/80 border border-slate-800 hover:border-slate-700 transition-colors"
                  >
                    <div>
                      <span className="block text-sm font-mono font-semibold text-slate-200">
                        {asset.name}
                      </span>
                      <span className="text-[11px] text-slate-400">{formatSize(asset.size)}</span>
                    </div>
                    <span className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-blue-600/20 text-blue-300 text-xs font-semibold">
                      <Download className="w-3.5 h-3.5" />
                      Pobierz
                    </span>
                  </a>
                ))}
              </div>
            )}
          </div>

          <div className="p-3.5 rounded-xl bg-blue-500/10 border border-blue-500/20 text-xs text-blue-200/90 leading-relaxed">
            <strong>Wskazówka:</strong> Aby wgrać firmware na hub LEGO, wejdź na{' '}
            <span className="font-mono underline">code.pybricks.com</span> (Chrome/Edge), wybierz
            instalację firmware i w opcjach zaawansowanych wskaż pobrany plik{' '}
            <span className="font-mono">phonepad-&lt;hub&gt;.zip</span> (nie rozpakowuj go).
          </div>
        </div>
      </div>
    </div>
  );
};
