/** Color estable por misión: la misma misión se pinta igual en todas las vistas. */
const PALETTE = ["#4FC3F7", "#7EE0B0", "#C9A4FF", "#FFD166", "#FF8FB1", "#FF9E6B", "#B7C4D6", "#9AD1D4"];
const assigned = new Map<string, string>();

export function missionColor(mission: string): string {
  if (!assigned.has(mission)) assigned.set(mission, PALETTE[assigned.size % PALETTE.length]);
  return assigned.get(mission)!;
}
