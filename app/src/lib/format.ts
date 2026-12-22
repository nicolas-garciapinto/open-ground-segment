/** Formatos de medidas orbitales para pantalla. */
export const fmtDeltaA = (m: number): string => {
  const sign = m > 0 ? "+" : m < 0 ? "−" : "";
  const a = Math.abs(m);
  return a >= 1000 ? `${sign}${(a / 1000).toFixed(1)} km` : `${sign}${a.toFixed(a >= 10 ? 0 : 1)} m`;
};

export const fmtSigned = (v: number, decimals: number): string =>
  (v > 0 ? "+" : v < 0 ? "−" : "") + Math.abs(v).toFixed(decimals);
