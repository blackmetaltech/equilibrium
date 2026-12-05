// Career balance (hand playtest 12-06): a player who does what the year reviews say must not be sold at month 36, the projection is steady, and "worth booking" counts the catalyst charge.
import { describe, expect, it } from 'vitest';
import { CareerError, MONTHS, PACE_WINDOW, PLANTS, advance, buyCatalyst, catPrice, decide, initCareer, levers, pace, runRate, score, taWeigh, type Career } from './model';
import { carefulDecisions, playCareer, recklessDecisions, reviewLeverDecisions, solverDecisions, type Decision } from './policy';

const SEEDS = Array.from({ length: 40 }, (_, i) => i + 1);
const median = (a: number[]): number => { const s = [...a].sort((x, y) => x - y); return s[Math.floor(s.length / 2)]!; };
const soldBy36 = (c: Career): boolean => (c.ending === 'sold' || c.ending === 'shut') && c.m <= 36;

describe('the levers-only engineer (does what the year reviews name)', () => {
  const lev = SEEDS.map((s) => playCareer(s, reviewLeverDecisions)), ref = SEEDS.map((s) => playCareer(s, solverDecisions));
  it('survives to month 36 on at least 90 % of 40 seeds', () => {
    const lost = lev.filter(soldBy36).length;
    expect(lost, `sold or shut by month 36: ${lost}/40`).toBeLessThanOrEqual(4);
  });
  it('still earns well below the reference engineer, who does what the reviews do not say', () => {
    const l = median(lev.map(score)), r = median(ref.map(score));
    expect(l, `levers ${(l / 1e6).toFixed(1)} vs reference ${(r / 1e6).toFixed(1)} MUSD`).toBeLessThan(0.8 * r);
  });
  it('an engineer who ignores the reviews still loses (reckless: sold or shut on every seed)', () => {
    for (const s of SEEDS.slice(0, 10)) expect(['sold', 'shut']).toContain(playCareer(s, recklessDecisions).ending);
  });
});

describe('worth booking counts the catalyst charge', () => {
  it('the net takes off the catalyst price until the catalyst is bought, then it is sunk and left out', () => {
    const c = initCareer(1, 'engineer'); for (let i = 0; i < 14; i++) advance(c, 1);
    const w = taWeigh(c, 'nh3', c.m + 2);
    expect(w.catUSD).toBe(catPrice(c, 'nh3')); expect(w.catUSD).toBeGreaterThan(0);
    expect(w.netUSD).toBeCloseTo(w.saveUSD + w.gainUSD - w.bookUSD - w.catUSD, 6);
    buyCatalyst(c, 'nh3');
    const w2 = taWeigh(c, 'nh3', c.m + 2);
    expect(w2.catUSD).toBe(0); expect(w2.netUSD).toBeCloseTo(w2.saveUSD + w2.gainUSD - w2.bookUSD, 6);
  });
  it('the turnaround lever carries the same net as the BOOK line, catalyst included', () => {
    for (const s of [1, 2, 3, 4, 5]) {
      const c = initCareer(s, 'engineer'); while (c.m < 24 && c.ending === '') { for (const d of carefulDecisions(c).filter((x) => x[0] === 'answer')) try { decide(c, d[0], ...d.slice(1)); } catch (e) { if (!(e instanceof CareerError)) throw e; } advance(c, 1); }
      for (const l of levers(c, pace(c)).filter((x) => x.key === 'turnaround')) expect(Number(l.vars.net)).toBeCloseTo(taWeigh(c, l.vars.plant as 'nh3', Number(l.vars.month) - 1).netUSD, 6);
    }
  });
});

describe('the projection is steady', () => {
  it('a month that owes its loss to the market (gas spike, spot dip) leaves the run rate where it was', () => {
    const c = initCareer(1, 'engineer'); for (let i = 0; i < 20; i++) advance(c, 1);
    for (const r of c.hist) { r.margin = 5e6; r.mkt = 0; }
    const before = runRate(c); expect(before).toBeCloseTo(5e6, 0);
    const last = c.hist[c.hist.length - 1]!; last.margin = -4e6; last.mkt = -9e6;   // the last month lost 9 MUSD to the market and earned the usual 5 otherwise
    expect(Math.abs(runRate(c) - before)).toBeLessThan(1e3);
    last.mkt = 0;   // the same loss with no market in it (an outage, say) does move it, by a PACE_WINDOW-th of the loss
    expect(before - runRate(c)).toBeCloseTo(9e6 / PACE_WINDOW, 0);
  });
  const quietSwings = (old: boolean): number[] => {
    const swings: number[] = [];
    for (const pol of [solverDecisions, carefulDecisions, reviewLeverDecisions]) for (const seed of SEEDS) {
      const c = initCareer(seed, 'engineer'), touched: boolean[] = []; let prev = NaN;
      while (c.ending === '') {
        const nl = c.log.length; let decided = false;
        for (const d of pol(c) as Decision[]) { try { decide(c, d[0], ...d.slice(1)); decided = true; } catch (e) { if (!(e instanceof CareerError)) throw e; } }
        advance(c, 1); if (c.ending !== '') break;
        touched.push(decided || c.log.slice(nl).some((l) => ['incident', 'critical', 'fine', 'turnaround', 'strike', 'event', 'penalty', 'decision', 'fix', 'contract'].includes(l.kind)));
        const p = (old ? score(c) + (MONTHS - c.m) * (c.hist.slice(-12).reduce((a, r) => a + r.margin, 0) / Math.min(12, c.hist.length)) : pace(c)) / 1e6, n = touched.length;
        if (c.m >= 12 && !isNaN(prev) && !touched[n - 1] && !(n > PACE_WINDOW && touched[n - 1 - PACE_WINDOW])) swings.push(Math.abs(p - prev));
        prev = p;
      }
    }
    return swings.sort((a, b) => a - b);
  };
  it('the old projection (plain 12-month mean, market included) breaks the same bound: the test is sharp', () => {
    const sw = quietSwings(true);
    expect(sw[Math.floor(sw.length * 0.9)]!).toBeGreaterThan(10);
  });
  it('adjacent months, when no event, penalty, incident, fine, turnaround or decision touched either end of the window, move the projection by at most 15 MUSD (90 % of them by 10 MUSD)', () => {
    const swings = quietSwings(false);
    expect(swings.length).toBeGreaterThan(200);
    expect(swings[swings.length - 1]!, 'largest quiet swing').toBeLessThanOrEqual(15);
    expect(swings[Math.floor(swings.length * 0.9)]!, 'p90').toBeLessThanOrEqual(10);
  });
});
void MONTHS; void PLANTS;
