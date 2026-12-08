import React from 'react';
import { PybricksHub } from '../types/pad';
import {
  X,
  Bluetooth,
  Cpu,
  Play,
  Square,
  Trash2,
  Plus,
  Radio,
  AlertCircle,
} from 'lucide-react';

interface HubsModalProps {
  hubs: PybricksHub[];
  bleSupported: boolean;
  bleError: string | null;
  onConnectReal: () => void;
  onAddSimulated: (type: PybricksHub['hubType']) => void;
  onDisconnect: (id: string) => void;
  onToggleProgram: (id: string) => void;
  onClose: () => void;
}

export const HubsModal: React.FC<HubModalPropsAlias> = ({
  hubs,
  bleSupported,
  bleError,
  onConnectReal,
  onAddSimulated,
  onDisconnect,
  onToggleProgram,
  onClose,
}) => {
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 backdrop-blur-sm p-4">
      <div className="w-full max-w-xl rounded-2xl bg-slate-900 border border-slate-700/80 shadow-2xl overflow-hidden flex flex-col max-h-[85vh]">
        <div className="flex items-center justify-between px-5 py-4 border-b border-slate-800">
          <div className="flex items-center gap-2.5">
            <div className="w-8 h-8 rounded-lg bg-blue-500/15 border border-blue-500/30 flex items-center justify-center text-blue-400">
              <Bluetooth className="w-4 h-4" />
            </div>
            <div>
              <h2 className="text-base font-bold text-slate-100">Huby Pybricks (BLE)</h2>
              <p className="text-xs text-slate-400">
                Połącz prawdziwy hub LEGO przez Web Bluetooth lub dodaj hub testowy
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

        <div className="p-5 space-y-4 overflow-y-auto flex-1">
          {bleError && (
            <div className="flex items-start gap-2.5 p-3.5 rounded-xl bg-red-500/10 border border-red-500/30 text-red-300 text-xs">
              <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
              <span>{bleError}</span>
            </div>
          )}

          {/* Action bar */}
          <div className="flex flex-wrap items-center gap-2">
            <button
              onClick={onConnectReal}
              disabled={!bleSupported}
              className="flex-1 min-w-[200px] inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-blue-600 hover:bg-blue-500 disabled:opacity-40 disabled:cursor-not-allowed text-white text-xs font-semibold shadow-lg shadow-blue-500/20 transition-colors"
            >
              <Bluetooth className="w-4 h-4" />
              {bleSupported ? 'Skanuj przez Web Bluetooth' : 'Brak Web Bluetooth w przeglądarce'}
            </button>

            <div className="flex items-center gap-1.5">
              <button
                onClick={() => onAddSimulated('City Hub')}
                className="inline-flex items-center gap-1.5 px-3 py-2.5 rounded-xl bg-slate-800 hover:bg-slate-700 text-slate-200 text-xs font-semibold transition-colors"
              >
                <Plus className="w-3.5 h-3.5" />
                Symuluj Hub
              </button>
            </div>
          </div>

          {/* Hub list */}
          <div className="space-y-2.5">
            {hubs.length === 0 ? (
              <div className="py-10 text-center rounded-xl border border-dashed border-slate-800 text-slate-500 text-xs">
                Brak połączonych hubów. Użyj Web Bluetooth lub dodaj hub testowy.
              </div>
            ) : (
              hubs.map((hub) => (
                <div
                  key={hub.id}
                  className="p-3.5 rounded-xl bg-slate-950/90 border border-slate-800 flex flex-col sm:flex-row sm:items-center justify-between gap-3"
                >
                  <div className="flex items-start gap-3">
                    <div
                      className={`w-9 h-9 rounded-xl flex items-center justify-center shrink-0 border ${
                        hub.isReady
                          ? 'bg-emerald-500/15 border-emerald-500/30 text-emerald-400'
                          : 'bg-slate-800 border-slate-700 text-slate-500'
                      }`}
                    >
                      {hub.isSimulated ? <Cpu className="w-4 h-4" /> : <Radio className="w-4 h-4" />}
                    </div>

                    <div>
                      <div className="flex items-center gap-2">
                        <span className="text-sm font-bold text-slate-100">{hub.name}</span>
                        <span
                          className={`px-1.5 py-0.5 rounded text-[10px] font-semibold uppercase ${
                            hub.isSimulated
                              ? 'bg-amber-500/15 text-amber-300 border border-amber-500/30'
                              : 'bg-blue-500/15 text-blue-300 border border-blue-500/30'
                          }`}
                        >
                          {hub.isSimulated ? 'Symulator' : 'BLE'}
                        </span>
                      </div>

                      <div className="mt-1 flex flex-wrap items-center gap-x-3 gap-y-1 text-[11px] text-slate-400 font-mono">
                        <span>Limit: {hub.hubLimit}B</span>
                        <span>Pakiety: {hub.packetsSent}</span>
                        <span className="text-slate-300 truncate max-w-[200px]" title={hub.lastPacketHex}>
                          HEX: {hub.lastPacketHex}
                        </span>
                      </div>
                    </div>
                  </div>

                  <div className="flex items-center gap-2 self-end sm:self-center">
                    <button
                      onClick={() => onToggleProgram(hub.id)}
                      disabled={!hub.isReady}
                      className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors ${
                        hub.isProgramRunning
                          ? 'bg-red-500/15 text-red-300 border border-red-500/30 hover:bg-red-500/25'
                          : 'bg-emerald-500/15 text-emerald-300 border border-emerald-500/30 hover:bg-emerald-500/25'
                      }`}
                    >
                      {hub.isProgramRunning ? (
                        <>
                          <Square className="w-3 h-3 fill-current" />
                          Stop
                        </>
                      ) : (
                        <>
                          <Play className="w-3 h-3 fill-current" />
                          Start
                        </>
                      )}
                    </button>

                    <button
                      onClick={() => onDisconnect(hub.id)}
                      className="p-1.5 rounded-lg text-slate-400 hover:text-red-400 hover:bg-red-500/10 transition-colors"
                      title="Rozłącz hub"
                    >
                      <Trash2 className="w-4 h-4" />
                    </button>
                  </div>
                </div>
              ))
            )}
          </div>
        </div>
      </div>
    </div>
  );
};

type HubModalPropsAlias = HubsModalProps;
