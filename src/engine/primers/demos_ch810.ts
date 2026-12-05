// Concept primers for chapters 8 to 10 and the Career (The Control Room, Turnaround, Hydraulics, The Works): the live demonstrations. Like demos.ts they only call the
// engine's own functions (src/sim/control, src/sim/ops, src/sim/hydraulics, src/sim/career) and add no physics of their own; the small sums around them
// (a tank's mass balance, a margin per tonne) are written out. A demo is never a stage's own setup where the engine allows another one; primers.test.ts checks
// every readout against every Call it answer.
//   feedback    a level tank, P-only against P and I: the offset a P-only loop leaves, and the integral that removes it
//   tuning      a bump test on a heated line: process gain, time constant and dead time, and the gain a tuning rule gives
//   ratio       a ratio station against a fixed flow when the leader flow moves
//   cascade     the quench flow loop inside the temperature loop (the engine's one cascade rig, L32's): the valve moves before the bed does
//   vote        k out of n sensors on a trip: false trips and misses a year (the engine's L33 scenarios, one trip point)
//   hazop       the guide words against the parameters of the node: how many pairs mean something
//   inerting    hydrogen into a loop that holds air, or after a nitrogen purge (the engine's start-up cards)
//   gastest     the gas left in a drained line against the limit for opening it (the engine's permit cards)
//   balance     four meters on one stream: a biased meter shows in every balance it sits on (the engine's reconciliation)
//   critical    a turnaround's critical path against the days with limited crews and crane (the engine's CPM and scheduler)
//   pump        the pump curve and the system curve (static head plus friction), and where they meet
//   margin      the Works: price per tonne less feed and energy per tonne, and the rate dial
//   upkeep      the Works: catalyst wear, inspections and turnaround down days against output
import { clamp, fitFopdt, imcPI, lagStep, pidInit, pidStep, ratioSetpoint, stepResponse, tankStep, type Fopdt, type PidCfg } from '../../sim/control';
import { SCENARIOS, evaluate } from '../../sim/control/cstr';
import { runL32 } from '../../sim/control/rigs';
import { DEVS, GUIDES, PARAMS } from '../../sim/ops/hazop';
import { SOP, SOP_CARDS, SOP_INIT } from '../../sim/ops/sop';
import { PERMIT, PERMIT_INIT, PERMIT_STEPS } from '../../sim/ops/permit';
import { runSteps } from '../../sim/ops/steps';
import { reconcile } from '../../sim/ops/recon';
import { cpm } from '../../sim/ops/turnaround';
import { EPS_STEEL, PIPES, PUMPS } from '../../sim/hydraulics/catalogue';
import { operatingPoint, pumpHead, pumpQZero, staticHead, systemHead, type Fluid, type System } from '../../sim/hydraulics/hydraulics';
import { DEFS, INSPECT_EVERY, initCareer, outputOf, riskOf, gasMul, setRate, taDays, taJobs, type Career, type PlantId } from '../../sim/career/model';
import { t } from '../../i18n';
import { bad, ctl, fmt, idx, rd, type DemoOut, type Series } from './demo_kit';

export const STOPS810 = {
  feedback: { kc: [1.5, 3, 6], ti: [0, 150, 50], sp: 40, q0: 40, q1: 46, area: 30, tauV: 6, stepAt: 30, len: 600 },
  tuning: { bump: [2, 4, 8], lam: [1, 2, 4, 8], proc: { K: 0.8, tau: 60, theta: 15 } as Fopdt, n: 240 },
  ratio: { ratio: [1.5, 2, 2.5], leader: [30, 45, 60, 90], nominal: 60 },
  cascade: { mKc: 1, mTauI: 200, sKc: 1, sTauI: 6, upto: 600, after: 120 },
  vote: { arr: [[1, 1], [1, 2], [2, 2], [2, 3]] as [number, number][], tripK: 350 },
  hazop: {},
  inerting: {},
  gastest: {},
  balance: { bias: [0, 1, 2, 3, 4], by: 8, truth: 80, noise: [0.3, -0.2, 0.1, -0.3] },
  critical: { crane: [1, 2], crew: [0, 4] },
  pump: { pipe: [1, 2, 3], dz: 6, zs: 1, pump: 'P3' },
  margin: { plant: 'meoh' as PlantId, rate: [0.6, 0.8, 1, 1.1], gas: [4, 6, 9] },
  upkeep: { plant: 'nh3' as PlantId, every: [24, 36, 48], horizon: 60 },
} as const;

const memo = new Map<string, unknown>();
const once = <T>(k: string, f: () => T): T => { if (!memo.has(k)) memo.set(k, f()); return memo.get(k) as T; };
const last = <T>(a: readonly T[]): T => a[a.length - 1]!;

// ---- chapter 8 ----
interface Fb { pv: number[]; end: number; peak: number; valve: number }
/** A level tank (the engine's tank step, PID and valve lag), P-only or PI, inflow stepped up by q1 - q0 at stepAt. */
function fbRun(kc: number, tauI: number): Fb {
  const s = STOPS810.feedback, cfg: PidCfg = { kc, tauI, tauD: 0, action: 'direct', bias: s.q0, lo: 0, hi: 100 }, st = pidInit(cfg);
  let h: number = s.sp, v: number = s.q0, u: number = s.q0, peak = 0;
  const pv: number[] = [];
  for (let k = 0; k < s.len; k++) {
    const qin = k < s.stepAt ? s.q0 : s.q1;
    u = pidStep(cfg, st, s.sp, h, 1);
    v = lagStep(v, u, s.tauV, 1);
    h = clamp(tankStep(h, qin, v, { area: s.area }, 1), 0, 100);
    pv.push(h); peak = Math.max(peak, Math.abs(h - s.sp));
  }
  const tail = pv.slice(-60), end = Math.abs(tail.reduce((a, b) => a + b, 0) / tail.length - s.sp);
  return { pv, end, peak, valve: u };
}
function feedbackDemo(i: number, j: number): DemoOut {
  const s = STOPS810.feedback, k = idx(s.kc, i < 0 ? 1 : i), m = idx(s.ti, j < 0 ? 0 : j), kc = s.kc[k]!, ti = s.ti[m]!;
  const r = fbRun(kc, ti);
  const pts: [number, number][] = r.pv.filter((_, q) => q % 6 === 0).map((y, q) => [q * 6, y] as [number, number]);
  return { ok: true, kind: 'feedback', controls: [ctl('kc', s.kc.map((x) => `${x}`), k), ctl('ti', s.ti.map((x, q) => t(`pr.stop.ti.${q}`)), m)],
    read: [rd('amount', 'kc', kc, '', 1), rd('amount', 'level_off', r.end, '%', 1), rd('amount', 'level_peak', r.peak, '%', 1), rd('amount', 'valve_end', r.valve, '%', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.timeS'), min: 0, max: s.len, unit: 's', q: 'rate' }, y: { label: t('pr.axis.level'), min: 30, max: 50, unit: '%', q: 'amount' },
      series: [{ q: 'amount', label: t('pr.ser.level'), pts }, { q: 'amount', label: t('pr.ser.sp'), pts: [[0, s.sp], [s.len, s.sp]], dash: true }],
      points: [{ x: s.len, y: last(r.pv), q: 'amount', label: `${fmt(last(r.pv), 1)} %` }], bands: [] } };
}

function tuningDemo(i: number, j: number): DemoOut {
  const s = STOPS810.tuning, k = idx(s.bump, i < 0 ? 1 : i), m = idx(s.lam, j < 0 ? 1 : j), du = s.bump[k]!, mult = s.lam[m]!;
  const r = stepResponse(s.proc, du, s.n, 1), fit = fitFopdt(r.t, r.y, du), tun = imcPI(fit, mult * fit.theta);
  const pts = ([[0, 0], ...r.t.map((x, q) => [x, r.y[q]!] as [number, number])] as [number, number][]).filter((_, q) => q % 4 === 0);
  const t63 = fit.theta + fit.tau, y63 = 0.632 * fit.K * du;
  return { ok: true, kind: 'tuning', controls: [ctl('bump', s.bump.map((x) => `${x} %`), k), ctl('lam', s.lam.map((x) => `${x}`), m)],
    read: [rd('temp', 'gain_k', fit.K, 'K/%', 2), rd('rate', 'tau_s', fit.tau, 's', 0), rd('rate', 'dead_s', fit.theta, 's', 0), rd('amount', 'kc_imc', tun.kc, '%/K', 2), rd('rate', 'ti_imc', tun.tauI, 's', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.timeS'), min: 0, max: s.n, unit: 's', q: 'rate' }, y: { label: t('pr.axis.rise'), min: 0, max: 8, unit: 'K', q: 'temp' },
      series: [{ q: 'temp', label: t('pr.ser.rise'), pts }], points: [{ x: fit.theta, y: 0, q: 'rate', label: `${fmt(fit.theta)} s` }, { x: t63, y: y63, q: 'temp', label: `${fmt(y63, 1)} K` }], bands: [] } };
}

function ratioDemo(i: number, j: number): DemoOut {
  const s = STOPS810.ratio, k = idx(s.ratio, i < 0 ? 1 : i), m = idx(s.leader, j < 0 ? 0 : j), R = s.ratio[k]!, lead = s.leader[m]!;
  const sp = ratioSetpoint(R, lead, 0, 400), fixed = R * s.nominal, mix = fixed / lead;
  return { ok: true, kind: 'ratio', controls: [ctl('rstn', s.ratio.map((x) => `${x}`), k), ctl('leader', s.leader.map((x) => `${x}`), m)],
    read: [rd('amount', 'leader_flow', lead, 'kmol/h', 0), rd('amount', 'follow_ratio', sp, 'kmol/h', 0), rd('amount', 'follow_fixed', fixed, 'kmol/h', 0), rd('amount', 'mix_fixed', mix, '', 2), rd('amount', 'mix_ratio', sp / lead, '', 2)],
    scene: { kind: 'bars', q: 'amount', unit: 'kmol/h', groups: [
      { label: t('pr.bar.leader'), segs: [{ sp: 'N2', name: t('pr.bar.leader'), v: lead }], total: lead },
      { label: t('pr.bar.on_ratio'), segs: [{ sp: 'H2', name: t('pr.bar.on_ratio'), v: sp }], total: sp },
      { label: t('pr.bar.fixed'), segs: [{ sp: 'H2', name: t('pr.bar.fixed'), v: fixed }], total: fixed },
    ] } };
}

function cascadeDemo(i: number): DemoOut {
  const s = STOPS810.cascade, k = idx([0, 1], i < 0 ? 1 : i), casc = k === 1;
  const run = (c: boolean): { dev: number[]; op: number[]; hdr: number } => once(`casc:${c}`, () => {
    const o = runL32(c, s.mKc, s.mTauI, s.sKc, s.sTauI), T0 = o.series.sp[0]!;
    return { dev: o.series.pv.map((v) => v - T0), op: o.series.op, hdr: o.hdrPeak };
  });
  const a = run(casc), b = run(!casc), at = 100;   // L32_RIG.hdrAt: the sag begins at 100 s
  const firstMove = (op: number[]): number => { const bias = op[0]!; for (let q = at; q < op.length; q++) if (Math.abs(op[q]! - bias) > 0.5) return q - at; return op.length - at; };
  const curve = (dev: number[]): [number, number][] => dev.slice(0, s.upto).filter((_, q) => q % 6 === 0).map((y, q) => [q * 6, y] as [number, number]);
  return { ok: true, kind: 'cascade', controls: [ctl('structure', [t('pr.stop.struct.0'), t('pr.stop.struct.1')], k)],
    read: [rd('temp', 'worst_err', a.hdr, 'K', 1), rd('rate', 'valve_first', firstMove(a.op), 's', 0), rd('temp', 'err_later', a.dev[at + s.after]!, 'K', 1)],
    scene: { kind: 'xy', x: { label: t('pr.axis.timeS'), min: 0, max: s.upto, unit: 's', q: 'rate' }, y: { label: t('pr.axis.err'), min: -5, max: 30, unit: 'K', q: 'temp' },
      series: [{ q: 'temp', label: t(casc ? 'pr.ser.cascade' : 'pr.ser.single'), pts: curve(a.dev) }, { q: 'temp', label: t(casc ? 'pr.ser.single' : 'pr.ser.cascade'), pts: curve(b.dev), dash: true }],
      points: [{ x: at + s.after, y: a.dev[at + s.after]!, q: 'temp', label: `${fmt(a.dev[at + s.after]!, 1)} K` }], bands: [] } };
}

function voteDemo(i: number): DemoOut {
  const s = STOPS810.vote, k = idx(s.arr, i < 0 ? 3 : i);
  const ev = (n: number, kk: number): { fal: number; miss: number } => once(`vote:${n}:${kk}`, () => {
    const e = evaluate({ sensors: n, k: kk, tripK: s.tripK, action: 'dump' });
    let fal = 0, miss = 0;
    for (const v of e.scenarios) { const per = SCENARIOS.find((x) => x.id === v.id)!.perYear; if (v.spurious) fal += per; if (v.missed) miss += per; }
    return { fal, miss };
  });
  const [kk, n] = s.arr[k]!, e = ev(n, kk);
  return { ok: true, kind: 'vote', controls: [ctl('arr', s.arr.map(([a, b]) => `${a} of ${b}`), k)],
    read: [rd('amount', 'sensors', n, '', 0), rd('amount', 'must_agree', kk, '', 0), rd('rate', 'false_trips', e.fal, 'per year', 1), rd('rate', 'missed_dem', e.miss, 'per year', 1)],
    scene: { kind: 'bars', q: 'rate', unit: t('pr.unit.per_year'), groups: s.arr.map(([a, b], q) => { const v = ev(b, a).fal; return { label: `${a} of ${b}`, segs: [{ sp: 'H2', name: `${a} of ${b}`, v }], total: v, ...(q === k ? { q: 'rate' as const } : {}) }; }) } };
}

// ---- chapter 9 ----
function hazopDemo(i: number): DemoOut {
  const m = idx(GUIDES, i < 0 ? 1 : i), g = GUIDES[m]!, cells = PARAMS.length * GUIDES.length, inCol = DEVS.filter((d) => d.guide === g).length;
  return { ok: true, kind: 'hazop', controls: [ctl('guide', GUIDES.map((x) => t(`pr.stop.guide.${x}`)), m)],
    read: [rd('amount', 'cells', cells, '', 0), rd('amount', 'in_col', inCol, '', 0), rd('amount', 'in_all', DEVS.length, '', 0), rd('amount', 'in_none', cells - DEVS.length, '', 0)],
    scene: { kind: 'bars', q: 'amount', unit: t('pr.unit.cells'), groups: GUIDES.map((x, q) => { const v = DEVS.filter((d) => d.guide === x).length; return { label: t(`pr.stop.guide.${x}`), segs: [{ sp: 'H2', name: x, v }], total: v, ...(q === m ? { q: 'amount' as const } : {}) }; }) } };
}

const SOP_ORDERS: string[][] = [
  ['cool_on', 'flare_on', 'circ_on', 'press_test', 'heat_slow', 'intro_h2'],
  ['cool_on', 'flare_on', 'purge', 'circ_on', 'press_test', 'heat_slow', 'intro_h2'],
];
function inertingDemo(i: number): DemoOut {
  const k = idx(SOP_ORDERS, i < 0 ? 0 : i), r = runSteps(SOP_CARDS, SOP_ORDERS[k]!, SOP_INIT), o2 = r.state['o2']!;
  const boom = r.events.filter((e) => e.kind === 'hazard' && e.code === 'explosion').length;
  return { ok: true, kind: 'inerting', controls: [ctl('first', [t('pr.stop.first.0'), t('pr.stop.first.1')], k)],
    read: [rd('amount', 'o2_in', o2, '%', 1), rd('amount', 'o2_limit', SOP.o2Loc, '%', 0), rd('amount', 'o2_ratio', o2 / SOP.o2Loc, '×', 1), rd('amount', 'explosions', boom, '', 0)],
    scene: { kind: 'bars', q: 'amount', unit: '%', groups: [
      { label: t('pr.bar.o2_loop'), segs: [{ sp: 'O2', name: t('pr.bar.o2_loop'), v: o2 }], total: o2 },
      { label: t('pr.bar.o2_limit'), segs: [{ sp: 'N2', name: t('pr.bar.o2_limit'), v: SOP.o2Loc }], total: SOP.o2Loc },
    ] } };
}

const GT_BASE = ['close_in_1', 'close_in_2', 'close_out_1', 'close_out_2', 'bleed_in', 'bleed_out', 'depress', 'blind', 'drain'];
const GT_ORDERS: string[][] = [
  [...GT_BASE, 'gas_test', 'lock', 'open_up'],
  [...GT_BASE, 'purge', 'gas_test', 'lock', 'open_up'],
  [...GT_BASE, 'purge', 'lock', 'open_up'],
];
function gastestDemo(i: number): DemoOut {
  const k = idx(GT_ORDERS, i < 0 ? 0 : i), r = runSteps(PERMIT_STEPS, GT_ORDERS[k]!, PERMIT_INIT), left = r.state['resid']!;
  const gas = r.events.filter((e) => e.kind === 'hazard' && e.code === 'gas').length;
  return { ok: true, kind: 'gastest', controls: [ctl('before', [t('pr.stop.before.0'), t('pr.stop.before.1'), t('pr.stop.before.2')], k)],
    read: [rd('amount', 'gas_left', left, '% LEL', 0), rd('amount', 'gas_limit', PERMIT.residPass, '% LEL', 0), rd('amount', 'test_pass', r.state['gas']!, '', 0), rd('amount', 'gas_flags', gas, '', 0)],
    scene: { kind: 'bars', q: 'amount', unit: t('pr.unit.pct_lel'), groups: [
      { label: t('pr.bar.gas_left'), segs: [{ sp: 'CH4', name: t('pr.bar.gas_left'), v: left }], total: left },
      { label: t('pr.bar.gas_limit'), segs: [{ sp: 'N2', name: t('pr.bar.gas_limit'), v: PERMIT.residPass }], total: PERMIT.residPass },
    ] } };
}

const BAL_A = [[1, -1, 0, 0], [0, 1, -1, 0], [0, 0, 1, -1]];
function balanceDemo(i: number): DemoOut {
  const s = STOPS810.balance, k = idx(s.bias, i < 0 ? 2 : i), y = s.noise.map((n, q) => s.truth + n + (q === k - 1 ? s.by : 0));
  const rc = reconcile(BAL_A, y, [1, 1, 1, 1]), open = rc.resid.filter((x) => Math.abs(x) > 0.5).length;
  const flagged = Math.max(...rc.z) > 1.96 ? rc.worst + 1 : 0;
  return { ok: true, kind: 'balance', controls: [ctl('meter', s.bias.map((x) => (x === 0 ? t('pr.stop.meter.none') : t('pr.stop.meter.n', { n: x }))), k)],
    read: [rd('mass', 'imb1', rc.resid[0]!, 't/h', 1), rd('mass', 'imb2', rc.resid[1]!, 't/h', 1), rd('mass', 'imb3', rc.resid[2]!, 't/h', 1), rd('amount', 'open_bal', open, '', 0), rd('amount', 'flagged', flagged, '', 0)],
    scene: { kind: 'bars', q: 'mass', unit: 't/h', groups: rc.resid.map((x, q) => ({ label: t('pr.bar.node', { n: q + 1 }), segs: [{ sp: 'H2', name: `${q + 1}`, v: Math.abs(x) }], total: Math.abs(x) })) } };
}

function criticalDemo(i: number, j: number): DemoOut {
  const s = STOPS810.critical, k = idx(s.crane, i < 0 ? 0 : i), m = idx(s.crew, j < 0 ? 0 : j), crane = s.crane[k]!, extra = s.crew[m]!;
  const jobs = taJobs(true), c = cpm(jobs), days = taDays(true, crane, extra);
  return { ok: true, kind: 'critical', controls: [ctl('crane', s.crane.map((x) => `${x}`), k), ctl('crew', s.crew.map((x) => (x === 0 ? t('pr.stop.crew.base') : t('pr.stop.crew.extra', { n: x }))), m)],
    read: [rd('rate', 'cp_days', c.length, 'days', 0), rd('rate', 'plan_days', days, 'days', 0), rd('rate', 'stretch', days - c.length, 'days', 0), rd('amount', 'on_cp', c.critical.length, '', 0)],
    scene: { kind: 'bars', q: 'rate', unit: t('pr.unit.days'), groups: [
      { label: t('pr.bar.cp'), segs: [{ sp: 'H2', name: t('pr.bar.cp'), v: c.length }], total: c.length },
      { label: t('pr.bar.with_limits'), segs: [{ sp: 'N2', name: t('pr.bar.with_limits'), v: days }], total: days },
    ] } };
}

// ---- chapter 10 ----
const COLD: Fluid = { name: 'water', rho: 998, mu: 1.0e-3, pVap: 2.3e3 };
function pumpSys(pi: number): System {
  const s = STOPS810.pump, pipe = PIPES[s.pipe[idx(s.pipe, pi)]!]!, D = pipe.idMm / 1000;
  return { fluid: COLD, dz: s.dz, zs: s.zs, pSuction: 101325, pDischarge: 101325, suction: { D: 0.1023, L: 6, K: 3, eps: EPS_STEEL }, discharge: { D, L: 150, K: 14, eps: EPS_STEEL } };
}
function pumpDemo(i: number): DemoOut {
  const s = STOPS810.pump, k = idx(s.pipe, i < 0 ? 1 : i), sys = pumpSys(k), p = PUMPS.find((x) => x.id === s.pump)!, op = operatingPoint(p, sys);
  if (!op.ok) return bad('pump');
  const qz = pumpQZero(p), grid = Array.from({ length: 25 }, (_, q) => (q / 24) * qz);
  const hs = staticHead(sys), fr = op.H - hs;
  return { ok: true, kind: 'pump', controls: [ctl('pipe', s.pipe.map((x) => `${PIPES[x]!.nps} in`), k)],
    read: [rd('pressure', 'static_head', hs, 'm', 1), rd('pressure', 'friction_head', fr, 'm', 1), rd('pressure', 'pump_head', op.H, 'm', 1), rd('amount', 'flow_m3h', op.Qh, 'm³/h', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.flow'), min: 0, max: Math.ceil(qz / 10) * 10, unit: 'm³/h', q: 'amount' }, y: { label: t('pr.axis.head'), min: 0, max: 40, unit: 'm', q: 'pressure' },
      series: [{ q: 'pressure', label: t('pr.ser.pump'), pts: grid.map((q) => [q, pumpHead(p, q)] as [number, number]) },
        { q: 'pressure', label: t('pr.ser.system'), pts: grid.map((q) => [q, systemHead(sys, q / 3600)] as [number, number]) },
        { q: 'pressure', label: t('pr.ser.static'), pts: [[0, hs], [Math.ceil(qz / 10) * 10, hs]], dash: true }],
      points: [{ x: op.Qh, y: op.H, q: 'pressure', label: `${fmt(op.Qh)} m³/h` }], bands: [] } };
}

// ---- the Career ----
const GJ = (c: Career, p: PlantId): number => DEFS[p].gasGJ * gasMul(c, p);
function marginDemo(i: number, j: number): DemoOut {
  const s = STOPS810.margin, k = idx(s.rate, i < 0 ? 2 : i), m = idx(s.gas, j < 0 ? 1 : j), p = s.plant, d = DEFS[p];
  const c = initCareer(7, 'standard'); c.gas = s.gas[m]!; setRate(c, p, s.rate[k]!);
  const out = outputOf(c, p), price = c.prices[p], feed = d.varUSD + GJ(c, p) * c.gas, per = price - feed, fixPer = d.fixUSD / 12 / out;
  const month = (out * per - d.fixUSD / 12) / 1e6;
  return { ok: true, kind: 'margin', controls: [ctl('rate', s.rate.map((x) => `${x}`), k), ctl('gasp', s.gas.map((x) => `${x}`), m)],
    read: [rd('money', 'price_t', price, 'USD/t', 0), rd('money', 'feed_t', feed, 'USD/t', 0), rd('money', 'left_t', per, 'USD/t', 0), rd('mass', 'out_t', out, 't/mo', 0), rd('money', 'fixed_t', fixPer, 'USD/t', 0), rd('money', 'month_m', month, 'MUSD', 1)],
    scene: { kind: 'bars', q: 'money', unit: 'USD/t', groups: [
      { label: t('pr.bar.price'), segs: [{ sp: 'H2', name: t('pr.bar.price'), v: price }], total: price },
      { label: t('pr.bar.feed'), segs: [{ sp: 'N2', name: t('pr.bar.feed'), v: feed }], total: feed },
      { label: t('pr.bar.left'), segs: [{ sp: 'O2', name: t('pr.bar.left'), v: Math.max(0, per) }], total: Math.max(0, per) },
    ] } };
}

interface Up { out: number[]; risk: number; endOut: number; avg: number; days: number; spend: number }
/** The plant month by month under the engine's ageing laws (catalyst decay, wear, months since inspection) and its own output and risk functions; a turnaround every `every` months
 *  renews catalyst and wear and costs `taDays` days of output. The readouts are one full cycle; the picture is the whole horizon. */
function upkeepRun(every: number, inspect: boolean): Up {
  const s = STOPS810.upkeep, p = s.plant, d = DEFS[p], c = initCareer(7, 'standard'), x = c.plants[p];
  const days = taDays(true, 1, 0);
  const out: number[] = [];
  let risk = 0, endOut = 0, cycle = 0, lost = 0;
  for (let m = 0; m < s.horizon; m++) {
    const fresh = m > 0 && m % every === 0;
    if (fresh) { x.cat = 1; x.wear = 0; x.insp = 0; }
    if (inspect && x.insp >= INSPECT_EVERY) x.insp = 0;
    const now = outputOf(c, p), down = fresh ? Math.min(30, days) / 30 : 0;
    out.push(now * (1 - down));
    if (m < every) { cycle += now; risk = Math.max(risk, riskOf(c, p)); endOut = now; if (m === 0) lost = now * (Math.min(30, days) / 30); }
    x.cat = Math.max(0.2, x.cat * (1 - d.decay * x.rate)); x.wear = Math.min(1, x.wear + d.wear * x.rate * x.rate); x.insp += 1;
  }
  return { out, risk, endOut, avg: (cycle - lost) / every, days, spend: (d.catUSD * 12) / every / 1e6 };
}
function upkeepDemo(i: number, j: number): DemoOut {
  const s = STOPS810.upkeep, k = idx(s.every, i < 0 ? 1 : i), m = idx([0, 1], j < 0 ? 0 : j), every = s.every[k]!, insp = m === 0;
  const r = upkeepRun(every, insp), lines: Series[] = s.every.map((e, q) => ({ q: 'mass', lq: 'rate', label: t('pr.ser.every', { n: e }), pts: upkeepRun(e, insp).out.map((y, mo) => [mo, y / 1000] as [number, number]), dash: q !== k }));
  return { ok: true, kind: 'upkeep', controls: [ctl('every', s.every.map((x) => `${x}`), k), ctl('inspect', [t('pr.stop.insp.0'), t('pr.stop.insp.1')], m)],
    read: [rd('mass', 'out_end', r.endOut, 't/mo', 0), rd('mass', 'out_avg', r.avg, 't/mo', 0), rd('rate', 'ta_days', (r.days * 12) / every, 'days/yr', 1), rd('money', 'cat_spend', r.spend, 'MUSD/yr', 2), rd('amount', 'risk_max', r.risk, '', 2)],
    scene: { kind: 'xy', x: { label: t('pr.axis.month'), min: 0, max: s.horizon, unit: '', q: 'rate' }, y: { label: t('pr.axis.out'), min: 0, max: 30, unit: '1000 t', q: 'mass' },
      series: lines, points: [{ x: s.horizon - 1, y: last(r.out) / 1000, q: 'mass', label: `${fmt(last(r.out) / 1000, 1)}` }], bands: [] } };
}

export const DEMOS810: Record<string, (i: number, j: number) => DemoOut> = {
  feedback: feedbackDemo, tuning: tuningDemo, ratio: ratioDemo, cascade: (i) => cascadeDemo(i), vote: (i) => voteDemo(i),
  hazop: (i) => hazopDemo(i), inerting: (i) => inertingDemo(i), gastest: (i) => gastestDemo(i), balance: (i) => balanceDemo(i), critical: criticalDemo,
  pump: (i) => pumpDemo(i), margin: marginDemo, upkeep: upkeepDemo,
};
