// The Chemical Library (data): one entry per chemical the game can make, the routes to it (catalogue reaction ids), the lego blocks of each
// route (the game's own unit types, by role) and the stage that opens to make it (a level id: a campaign job or a LIB_* stage). Player text
// is in src/locales/en/library.ts (`lib.<id>.name`, `.used`, `.route.<route>`); every number behind an entry lives with its reaction and
// species (src/data/*.gen.ts, conf flags) and its stage's oracle, named in `provenance`. Checked by src/library/catalogue.test.ts.
// Mapping of the campaign chemicals read off the level headers and unit lists (src/levels/l*.ts), 2026-11-29.

export type BlockRole = 'feed' | 'reactor' | 'separation' | 'heat' | 'pressure' | 'recycle' | 'safety' | 'product';
/** A block of a route. `hall`: equipment that stands in the stage's plant in the hall (lib_dressing.gd) but is not a part the player places; `unit` then
 * only picks its drawn symbol and `label` names it (lib.part.<label>). */
export interface LibBlock { role: BlockRole; unit: string; label?: string; hall?: true }
export interface LibRoute {
  id: string;
  /** Catalogue reaction ids, in flow order. */
  reactions: string[];
  blocks: LibBlock[];
  /** The level that builds this route. */
  stage: string;
}
export interface LibEntry {
  id: string;
  /** Plain formula (ASCII digits); the query adds the subscript form. */
  formula: string;
  /** The catalogue species that is the product. */
  species: string;
  /** organic / inorganic, for grouping on the shelf. */
  family: 'inorganic' | 'organic';
  routes: LibRoute[];
  /** The stage the Library opens for this chemical (one of the routes' stages). */
  stage: string;
  /** Where the numbers come from, short (the full trail is in the reaction / species `src` and the named oracle). */
  provenance: string;
}
/** Chemicals looked at for the Library and not shipped, with the reason (developer-facing; kept so nobody adds them back without the data). */
export interface LibCut { id: string; formula: string; family: 'inorganic' | 'organic'; reason: string }

const b = (role: BlockRole, unit: string): LibBlock => ({ role, unit });
const h = (role: BlockRole, unit: string, label: string): LibBlock => ({ role, unit, label, hall: true });

export const LIBRARY: readonly LibEntry[] = [
  {
    id: 'ammonia', formula: 'NH3', species: 'NH3', family: 'inorganic', stage: 'L19',
    routes: [
      { id: 'loop', reactions: ['R1'], stage: 'L19', blocks: [b('feed', 'feed'), b('feed', 'mixer3'), b('reactor', 'eq_reactor'), b('heat', 'cooler'), b('separation', 'nh3_sep'), b('recycle', 'compressor'), b('product', 'product')] },
      { id: 'bench', reactions: ['R1'], stage: 'L01', blocks: [b('feed', 'feed'), b('feed', 'mixer'), b('reactor', 'stoich_reactor'), b('separation', 'nh3_sep'), b('product', 'product')] },
      { id: 'gas', reactions: ['R6', 'R5', 'R1'], stage: 'L28', blocks: [b('feed', 'feed'), b('heat', 'hx'), b('reactor', 'reformer'), b('heat', 'boiler'), b('reactor', 'eq_reactor'), b('separation', 'flash'), b('separation', 'co2_removal'), b('reactor', 'methanator'), b('recycle', 'compressor'), b('separation', 'nh3_sep'), b('recycle', 'splitter'), b('product', 'product')] },
    ],
    provenance: 'R1 K(T) from NIST-JANAF species data (FETCHED); loop oracles EQ-CE-006 and haber_loop fixture',
  },
  {
    id: 'sulfuric_acid', formula: 'H2SO4', species: 'H2SO4(l)', family: 'inorganic', stage: 'L25',
    routes: [
      { id: 'contact', reactions: ['R2', 'R11'], stage: 'L25', blocks: [b('feed', 'feed'), b('reactor', 'packed_bed'), b('heat', 'cooler'), b('heat', 'heater'), b('separation', 'absorber'), b('safety', 'stack'), b('product', 'product')] },
      { id: 'burner', reactions: ['R10'], stage: 'L02', blocks: [b('feed', 'feed'), b('feed', 'compressor'), b('feed', 'mixer'), b('reactor', 'burner'), b('safety', 'stack')] },
      { id: 'staircase', reactions: ['R2'], stage: 'L13', blocks: [b('feed', 'feed'), b('reactor', 'eq_bed'), b('heat', 'boiler'), b('product', 'product')] },
    ],
    provenance: 'R2 K(T) from NIST-JANAF (FETCHED), K2 Eklund kinetics (F2); H2SO4(l) constant-Cp data SNIP; so2_beds and dcda fixtures',
  },
  {
    id: 'nitric_acid', formula: 'HNO3', species: 'HNO3(l)', family: 'inorganic', stage: 'L26',
    routes: [
      { id: 'ostwald', reactions: ['R7', 'R8'], stage: 'L26', blocks: [b('feed', 'feed'), b('heat', 'heater'), b('feed', 'mixer'), b('reactor', 'gauze_burner'), b('heat', 'boiler'), b('heat', 'cooler'), b('reactor', 'eq_reactor'), b('separation', 'hno3_absorber'), b('safety', 'stack'), b('product', 'product')] },
    ],
    provenance: 'R7/R8 from NIST-JANAF species data; gauze yields EU BREF LVIC-AAF 2007 (K9, FETCHED); absorber fixed recovery (GAME)',
  },
  {
    id: 'hydrogen', formula: 'H2', species: 'H2', family: 'inorganic', stage: 'L28',
    routes: [
      { id: 'smr', reactions: ['R6', 'R5'], stage: 'L28', blocks: [b('feed', 'feed'), b('heat', 'hx'), b('reactor', 'reformer'), b('heat', 'boiler'), b('reactor', 'eq_reactor'), b('heat', 'cooler'), b('separation', 'flash'), b('separation', 'co2_removal'), b('reactor', 'methanator')] },
      { id: 'shift', reactions: ['R5'], stage: 'L12', blocks: [b('feed', 'feed'), b('feed', 'mixer'), b('feed', 'compressor'), b('reactor', 'eq_reactor'), b('product', 'product')] },
    ],
    provenance: 'R6/R5 K(T) from NIST-JANAF (FETCHED), checked against Xu-Froment and Moe correlations (docs/research/thermo.md)',
  },
  {
    id: 'methanol', formula: 'CH3OH', species: 'CH3OH', family: 'organic', stage: 'L22',
    routes: [
      { id: 'loop', reactions: ['R4', 'R5'], stage: 'L22', blocks: [b('feed', 'feed'), b('feed', 'mixer'), b('heat', 'heater'), b('reactor', 'tubular'), b('heat', 'cooler'), b('separation', 'flash'), b('recycle', 'splitter'), b('recycle', 'compressor'), b('product', 'product')] },
    ],
    provenance: 'K3 Vanden Bussche-Froment 1996 kinetics (FETCHED); R4/R5 K(T) from NASA/NIST species data, checked against Graaf 1986',
  },
  {
    id: 'ethanol', formula: 'C2H5OH', species: 'C2H5OH(l)', family: 'organic', stage: 'L23',
    routes: [
      { id: 'ferment', reactions: ['R12'], stage: 'L23', blocks: [b('feed', 'feed'), b('reactor', 'fermenter'), b('separation', 'column'), b('product', 'product')] },
    ],
    provenance: 'K8 yeast kinetics (Luong 1985 with GAME terms); ethanol-water NRTL column (docs/research/vle_binary.py)',
  },
  {
    id: 'propylene_glycol', formula: 'C3H8O2', species: 'C3H8O2', family: 'organic', stage: 'L24',
    routes: [
      { id: 'hydration', reactions: ['R18'], stage: 'L24', blocks: [b('feed', 'feed'), b('reactor', 'cstr'), b('safety', 'relief'), b('safety', 'interlock'), b('recycle', 'splitter'), b('product', 'product')] },
    ],
    provenance: 'K7 Fogler Ex. 12-3 CSTR (F2): three steady states; dH -83.7 kJ/mol from the book',
  },
  {
    id: 'ethyl_acetate', formula: 'CH3COOC2H5', species: 'CH3COOC2H5(l)', family: 'organic', stage: 'LIB_ETHYL_ACETATE',
    routes: [
      { id: 'ester', reactions: ['R21'], stage: 'LIB_ETHYL_ACETATE', blocks: [b('feed', 'feed'), b('feed', 'mixer'), b('reactor', 'eq_reactor'), h('separation', 'flash', 'distillation'), b('product', 'product')] },
    ],
    provenance: 'Kx = 4 (Berthelot 1862 limit; value SNIP, about 10 %); liquids NIST WebBook; stage numbers docs/research/library_oracles.py',
  },
  {
    id: 'styrene', formula: 'C8H8', species: 'C8H8', family: 'organic', stage: 'LIB_STYRENE',
    routes: [
      { id: 'dehydrogenation', reactions: ['R22'], stage: 'LIB_STYRENE', blocks: [b('feed', 'feed'), b('feed', 'mixer'), b('reactor', 'eq_reactor'), h('separation', 'flash', 'three_phase'), b('product', 'product'), h('heat', 'heater', 'superheater'), h('heat', 'cooler', 'condenser')] },
    ],
    provenance: 'R22 K(T) from NASA polynomials anchored to NIST dfH (FETCHED), within 5 % of a textbook correlation; limits 640 C, 0.4 bar GAME; docs/research/library_oracles.py',
  },
  // second shelf (2026-11-29): gas-phase equilibria, K(T) from the species polynomials, each checked against an independent table (library_oracles.py 3)
  {
    id: 'dimethyl_ether', formula: 'CH3OCH3', species: 'CH3OCH3', family: 'organic', stage: 'LIB_DME',
    routes: [
      { id: 'dehydration', reactions: ['R23'], stage: 'LIB_DME', blocks: [b('feed', 'feed'), b('reactor', 'eq_reactor'), b('product', 'product'), h('heat', 'cooler', 'reactor_cooler')] },
    ],
    provenance: 'R23 K(T) from NASA polynomials (FETCHED), within 3 % of Aguayo 2007 at 85-115 C and 16-24 % above it at 250-350 C (goal holds for both); light-off 250 C GAME; library_oracles.py 3a',
  },
  {
    id: 'cyclohexane', formula: 'C6H12', species: 'C6H12', family: 'organic', stage: 'LIB_CYCLOHEXANE',
    routes: [
      { id: 'hydrogenation', reactions: ['R24'], stage: 'LIB_CYCLOHEXANE', blocks: [b('feed', 'feed'), b('feed', 'mixer'), b('reactor', 'eq_reactor'), b('product', 'product'), h('pressure', 'relief', 'high_pressure'), h('heat', 'cooler', 'product_cooler')] },
    ],
    provenance: 'R24 K(T) from NASA polynomials (FETCHED), 6-11 % below NBS C461 (1947) at 400-600 K (goal holds for both); 230 C floor GAME; library_oracles.py 3b',
  },
  {
    id: 'ethylbenzene', formula: 'C8H10', species: 'C8H10', family: 'organic', stage: 'LIB_ETHYLBENZENE',
    routes: [
      { id: 'alkylation', reactions: ['R25'], stage: 'LIB_ETHYLBENZENE', blocks: [b('feed', 'feed'), b('feed', 'mixer'), b('reactor', 'eq_reactor'), b('product', 'product'), h('heat', 'cooler', 'reactor_cooler'), h('recycle', 'splitter', 'benzene_recycle')] },
    ],
    provenance: 'R25 K(T) from NASA (benzene, anchored ethylbenzene) and NIST-JANAF (ethylene) data (FETCHED), 6-7 % above NBS C461 (1947); diethylbenzene not modelled; window 370-450 C, 25 bar GAME; library_oracles.py 3c',
  },
  {
    id: 'propylene', formula: 'C3H6', species: 'C3H6', family: 'organic', stage: 'LIB_PROPYLENE',
    routes: [
      { id: 'reheat', reactions: ['R26'], stage: 'LIB_PROPYLENE', blocks: [b('feed', 'feed'), b('heat', 'heater'), b('reactor', 'eq_reactor'), b('product', 'product'), h('heat', 'burner', 'fuel_gas')] },
    ],
    provenance: 'R26 K(T) from NASA polynomials (FETCHED), 4-8 % below NBS C461 (1947) at 700-923 K (goal holds for both); adiabatic beds; heater 650 C, 2 bar GAME; library_oracles.py 3d',
  },
  {
    id: 'ethylene', formula: 'C2H4', species: 'C2H4', family: 'organic', stage: 'LIB_ETHYLENE',
    routes: [
      { id: 'cracking', reactions: ['R27'], stage: 'LIB_ETHYLENE', blocks: [b('feed', 'feed'), b('feed', 'mixer'), b('reactor', 'eq_reactor'), b('product', 'product'), h('heat', 'heater', 'furnace'), h('heat', 'cooler', 'quench')] },
    ],
    provenance: 'R27 K(T) from NASA (ethane) and NIST-JANAF (ethylene) data (FETCHED), 5-8 % above NBS C461 (1947); the equilibrium is an upper bound for a cracking coil; 875 C, 1.5 bar, 1 mol/mol steam GAME; library_oracles.py 3e',
  },
  {
    id: 'isobutene', formula: 'C4H8', species: 'C4H8', family: 'organic', stage: 'LIB_ISOBUTENE',
    routes: [
      { id: 'vacuum', reactions: ['R28'], stage: 'LIB_ISOBUTENE', blocks: [b('feed', 'feed'), b('reactor', 'eq_reactor'), b('product', 'product'), h('pressure', 'compressor', 'vacuum')] },
    ],
    provenance: 'R28 K(T) from NASA polynomials, isobutane anchored to NIST dfH (FETCHED), 9-13 % below NBS C461 (1947) (goal holds for both); 620 C, 0.3 bar GAME; library_oracles.py 3f',
  },
];

/** Looked at and not shipped (2026-11-29; the first six retried for the second shelf). A wrong number is worse than a missing chemical. */
export const LIBRARY_CUT: readonly LibCut[] = [
  { id: 'acetic_acid', formula: 'CH3COOH', family: 'organic', reason: 'Retried 2026-11-29, still cut. Methanol carbonylation runs in the liquid with a dissolved Rh/Ir-iodide catalyst; the only honest model here is rx_stoich with a stated selectivity, so the stage would teach nothing a campaign job does not, and gas-phase acetic acid dimerises, which the ideal-gas thermo cannot carry (the NASA set is the monomer).' },
  { id: 'ethylene_glycol', formula: 'C2H6O2', family: 'organic', reason: 'Retried 2026-11-29, still cut. The lesson (water excess against di- and triethylene glycol) is the series-parallel rate ratio of EO hydration, not an equilibrium; no kinetic unit or sourced rate pair for it exists in the engine, and rx_stoich with a typed selectivity would hand the player the answer.' },
  { id: 'formaldehyde', formula: 'CH2O', family: 'organic', reason: 'Retried 2026-11-29, still cut. Gas data exist (NASA HCHO), but formaldehyde is made by oxidation (silver or oxide catalyst) limited by selectivity and the methanol-in-air flammable range; the dehydrogenation equilibrium alone is not how it is made, and no independent K check was found.' },
  { id: 'urea', formula: 'CH4N2O', family: 'organic', reason: 'Retried 2026-11-29, still cut. Two liquid-phase equilibria through ammonium carbamate at 140-200 bar with large non-idealities; no measured K set was found that the Kx rule could carry, and the species have no thermo in the catalogue.' },
  { id: 'vinyl_chloride', formula: 'C2H3Cl', family: 'organic', reason: 'Retried 2026-11-29, still cut. EDC cracking is kinetically limited (50-60 % per pass) and the fetched NASA file holds no EDC or VCM set; the conversion would be a typed number without a source in hand.' },
  { id: 'biodiesel', formula: 'C19H36O2', family: 'organic', reason: 'Retried 2026-11-29, still cut. Triglycerides have no primary thermo, the transesterification runs in two liquid phases (glycerol separates), and the three-step equilibrium constants found vary by an order of magnitude.' },
  { id: 'ethylene_oxide', formula: 'C2H4O', family: 'organic', reason: 'Irreversible partial oxidation of ethylene run inside the flammable envelope; the lever is catalyst selectivity (kinetics), not an equilibrium, so an equilibrium stage would teach the wrong thing.' },
  { id: 'acetaldehyde', formula: 'CH3CHO', family: 'organic', reason: 'NASA CH3CHO matches the NIST dfH, but no independent K was in hand: the measured values (Franckaerts and Froment 1964) were not reachable, and a K from a single data set is not checked.' },
  { id: 'acetone', formula: 'CH3COCH3', family: 'organic', reason: 'No acetone set in the fetched NASA file (its C3H6O is propylene oxide, H298 -93.7 kJ/mol against about -217 for acetone); the Burcat database and the measured K of isopropanol dehydrogenation (Kolb and Burwell 1945) were not reachable.' },
  { id: 'mtbe', formula: 'C5H12O', family: 'organic', reason: 'Liquid-phase equilibrium whose published K are activity-based (with UNIFAC activity coefficients), not the mole-fraction Kx the engine can carry; no MTBE thermo in the fetched file.' },
  { id: 'cumene', formula: 'C9H12', family: 'organic', reason: 'No cumene set in the fetched NASA file, and the step to phenol (hydroperoxide cleavage) is not an equilibrium.' },
  { id: 'benzene', formula: 'C6H6', family: 'organic', reason: 'The data are in hand (R24 reversed), but at reformer conditions (450-520 C, 3-30 bar, 4 mol hydrogen per mol) the equilibrium is 93-99.99 % whatever is done, so there is no lever to teach; benzene is really recovered from reformate and pyrolysis gasoline mixtures.' },
];

export const libraryEntry = (id: string): LibEntry | undefined => LIBRARY.find((e) => e.id === id);
