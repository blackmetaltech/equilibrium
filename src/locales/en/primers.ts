// Concept primer cards (src/engine/primers/cards.ts): titles, steps, captions and formulas, and the labels of the live demos (demos.ts).
// Rules: sentence case, short and plain, no digits in a step (every number on a card comes from the engine's demo), never a stage's answer,
// a word is taught on its own card before any card or stage uses it (src/primer-terms.test.ts), a formula only on a card's last step.
export const primers: Record<string, string> = {
  // ---- chrome ----
  'pr.kicker': 'Before you start', 'pr.kicker.basics': 'The basics', 'pr.kicker.again': 'Concept card',
  'pr.page': 'Card {n} of {of}', 'pr.step': 'Step {n} of {of}',
  'pr.skip': 'Skip', 'pr.back': 'Back', 'pr.next': 'Next', 'pr.go': 'To the job', 'pr.close': 'Close',
  'pr.try': 'Try it', 'pr.list.title': 'Concepts', 'pr.list.sub': 'Every concept card, in the order the jobs bring them in. Open any one again.',
  'pr.list.ch': 'Chapter {n}', 'pr.list.ch0': 'Night shift', 'pr.list.lib': 'Chemical library stages use cards from chapters one to three.',
  'pr.list.later': 'Chapters four to ten have no concept cards yet.', 'pr.again': 'Concepts for this job',
  'pr.err.solve': 'The engine could not solve this demo.', 'pr.err.unknown': 'Unknown demo.',

  // ---- chapter 0 ----
  'pr.night.title': 'A converter and its ceiling',
  'pr.night.s1': 'A converter is a tall steel vessel packed with catalyst: small pellets that help gases react without being used up. Hot gas goes in, and part of it comes out as product.',
  'pr.night.s2': 'Not all of it reacts, because the product also breaks back down. The gas stops changing at a ceiling, the most it can make. That balance is called equilibrium.',
  'pr.night.s3': 'Hotter gas reacts faster, but for this converter the ceiling is lower when hotter, so the cooler before it matters. Below its light-off temperature the catalyst falls asleep.',
  'pr.night.cap': 'This picture is a small methanol converter at {P} bar. The night-shift converter makes ammonia; its curve has the same shape.',

  // ---- chapter 1 ----
  'pr.moles.title': 'Count molecules, not kilograms',
  'pr.moles.s1': 'Gases react molecule by molecule. A hydrogen molecule is very light; a carbon dioxide molecule is much heavier.',
  'pr.moles.s2': 'So chemists count molecules in moles. A mole is always the same huge number of molecules. Plants count in kilomoles (kmol): a thousand moles.',
  'pr.moles.s3': 'The molar mass is the mass of one mole. Divide kilograms by the molar mass and you get kilomoles. Pick a gas: the same kilograms are a very different count.',
  'pr.moles.f': 'kmol = kg ÷ molar mass (kg per kmol)',
  'pr.moles.cap': 'Bars: kilomoles in the same mass of each gas.',

  'pr.recipe.title': 'A reaction is a recipe in moles',
  'pr.recipe.s1': 'A reaction equation says which molecules meet and how many of each. Two carbon monoxide and one oxygen make two carbon dioxide.',
  'pr.recipe.s2': 'Atoms are only rearranged, never made or lost, so the mass that goes in comes out. The number of molecules can change.',
  'pr.recipe.s3': 'The numbers are a ratio of moles, not of kilograms. Feed too little of one and it runs out first: that one is the limiting reagent, and the rest of the other comes out unreacted.',
  'pr.recipe.f': '2 CO + O₂ → 2 CO₂',
  'pr.recipe.cap': 'One dot per kilomole.',

  'pr.air.title': 'Air, mole fractions and excess air',
  'pr.air.s1': 'Air is a mixture. About a fifth of its molecules are oxygen and nearly all the rest are nitrogen. The nitrogen does not burn, but it is warmed and carried out with the gas.',
  'pr.air.s2': 'A mole fraction is one gas’s share of the molecules in a mixture. Times a hundred, it is a mole percent.',
  'pr.air.s3': 'A flame needs a set amount of oxygen. Air beyond that is excess air, counted as a percentage of what the flame needs. More excess air dilutes the gas that leaves.',
  'pr.air.cap': 'Carbon monoxide burned with air.',

  'pr.atoms.title': 'Atoms in, atoms out',
  'pr.atoms.s1': 'When a fuel burns completely, every carbon atom ends up in carbon dioxide and every hydrogen atom ends up in water.',
  'pr.atoms.s2': 'So the gas that leaves tells you what burned: the carbon dioxide counts the carbon, and twice the water counts the hydrogen.',
  'pr.atoms.s3': 'The oxygen used is one for each carbon dioxide plus a half for each water. Pick a fuel and check the count.',
  'pr.atoms.f': 'O₂ used = CO₂ + ½ H₂O',
  'pr.atoms.cap': 'One kilomole of fuel an hour, burned completely. One dot per half kilomole.',

  'pr.limiting.title': 'Which one runs out first',
  'pr.limiting.s1': 'Feeds often come by mass. First turn each one into moles with its molar mass.',
  'pr.limiting.s2': 'Then divide each by its number in the equation. The smallest share runs out first: that is the limiting reagent.',
  'pr.limiting.s3': 'Everything made is set by the limiting reagent. The other feed is partly left over; plants call that the excess.',
  'pr.limiting.cap': 'Methane and oxygen by mass. Bars: kilomoles divided by the number in the equation.',

  // ---- chapter 2 ----
  'pr.heat.title': 'Reactions give off or take in heat',
  'pr.heat.s1': 'Burning gives off heat: the products hold less energy than the reactants did. Some reactions take heat in instead.',
  'pr.heat.s2': 'The heat of reaction, ΔH, is that energy for the equation as written, in kilojoules per mole. Negative means heat given off; positive means heat taken in.',
  'pr.heat.s3': 'Divide the moles reacting each second by their number in the equation, then multiply by ΔH. That is the heat rate, in kilowatts or megawatts.',
  'pr.heat.f': 'heat rate = (moles per second ÷ number in the equation) × ΔH',
  'pr.heat.cap': 'Heat of reaction at room temperature, from the game’s data tables.',

  'pr.duty.title': 'Heat duty and steam',
  'pr.duty.s1': 'Cooling a hot gas takes heat out of it. The heat moved each second is the duty, in megawatts.',
  'pr.duty.s2': 'A boiler puts that heat into water and makes steam. Each kilogram of steam needs a set amount of heat, so the duty sets how much steam you make.',
  'pr.duty.s3': 'The gas can never be cooled below the boiling water on the other side. The colder you take it, the more steam, until it gets close to that line.',
  'pr.duty.cap': 'Hot air cooled in a boiler that raises steam at {bar} bar.',

  'pr.flame.title': 'Where the heat goes',
  'pr.flame.s1': 'In a burner with no cooling, all the heat of reaction stays in the gas and warms it. No heat in or out through the walls is called adiabatic.',
  'pr.flame.s2': 'How hot it gets depends on how much gas shares the heat. More air means more gas to warm, so a cooler flame.',
  'pr.flame.s3': 'Pick the excess air and watch the flame temperature. With little excess air the flame runs hottest and can damage the lining; too much air carries the heat out of the stack.',
  'pr.flame.cap': 'Methane burned with air that starts at room temperature.',

  'pr.hess.title': 'Heat depends only on start and end',
  'pr.hess.s1': 'Sulfur can burn to sulfur trioxide in one go, or first to sulfur dioxide and then on to sulfur trioxide.',
  'pr.hess.s2': 'Both roads start and end in the same place, so their heats add up to the same total. This is Hess’s law.',
  'pr.hess.s3': 'So you can add the heats of steps you know to get the heat of a road you cannot measure directly. Flip the chips to compare the roads.',
  'pr.hess.f': 'ΔH(one road) = ΔH₁ + ΔH₂',

  'pr.hx.title': 'Buy the heat once',
  'pr.hx.s1': 'A heat exchanger lets a hot stream and a cold stream flow past each other through metal walls. Heat moves from hot to cold; the streams never mix.',
  'pr.hx.s2': 'Flowing in opposite directions works best. The smallest gap between the two temperature lines is the approach. Heat never flows from cold to hot, so the gap cannot close.',
  'pr.hx.s3': 'More area moves more heat, but each extra square metre moves less than the one before. A small approach needs a lot of area, and area costs money.',
  'pr.hx.cap': 'Hot gas and cold air flowing in opposite directions.',

  'pr.bomb.title': 'Sealed or open: ΔU and ΔH',
  'pr.bomb.s1': 'In an open burner the gases push the air back as they grow, or let it in as they shrink. In a sealed steel bomb they cannot.',
  'pr.bomb.s2': 'The heat measured in the open, at constant pressure, is ΔH. In the sealed bomb, at constant volume, it is ΔU.',
  'pr.bomb.s3': 'They differ by the work the gas does: the change in moles of gas, Δn, times R times the temperature in kelvin. No change in gas moles, no difference.',
  'pr.bomb.f': 'ΔU = ΔH − Δn × R × T',

  'pr.gibbs.title': 'Which way a reaction wants to go',
  'pr.gibbs.s1': 'Heat is not the whole story. A reaction that makes more gas molecules also spreads out, and that spreading is measured by the entropy change, ΔS.',
  'pr.gibbs.s2': 'The Gibbs energy weighs both. The more negative ΔG is, the further the reaction goes before it stops. When it is positive, a little product still forms.',
  'pr.gibbs.s3': 'Steam reforming takes in heat but makes more molecules. Cold, ΔG is positive; hot enough, it turns negative. Move the temperature and find where it turns.',
  'pr.gibbs.f': 'ΔG = ΔH − T × ΔS',
  'pr.gibbs.cap': 'Methane and steam to carbon monoxide and hydrogen.',

  // ---- chapter 3 ----
  'pr.ceiling.title': 'Reactions run both ways',
  'pr.ceiling.s1': 'Many reactions run both ways at once: reactants make products, and products fall back into reactants.',
  'pr.ceiling.s2': 'When both run at the same pace, the mixture stops changing: equilibrium. The share of a feed that has reacted is its conversion, and waiting longer does not raise it.',
  'pr.ceiling.s3': 'Start from either side and you reach the same mixture. The equilibrium constant, K, says where that mixture lies, and K depends on temperature only.',
  'pr.ceiling.cap': 'The demo converter at {P} bar and {T} °C: carbon monoxide and hydrogen make methanol. One dot per kilomole.',

  'pr.partial.title': 'Partial pressure',
  'pr.partial.s1': 'In a gas mixture each gas pushes on the walls as if it were alone. Its share of the pressure is its partial pressure.',
  'pr.partial.s2': 'A partial pressure is the gas’s mole fraction times the total pressure, and the partial pressures add up to the total.',
  'pr.partial.s3': 'For these sums the pressure is absolute, counted from vacuum, written bar(a). A gauge reads how far above the room it is, about one bar less.',
  'pr.partial.f': 'partial pressure = mole fraction × total pressure',
  'pr.partial.cap': 'The demo converter’s gas at equilibrium, {T} °C.',

  'pr.shift.title': 'Heat and pressure move the ceiling',
  'pr.shift.s1': 'A reaction that gives off heat goes less far when hotter: its K falls as the temperature rises. One that takes heat in goes further when hotter.',
  'pr.shift.s2': 'If the products have fewer gas molecules, a higher pressure pushes the mixture forward. K does not change; the partial pressures rearrange around it. Equal numbers: pressure does nothing.',
  'pr.shift.s3': 'Push on an equilibrium and it shifts to ease the push: Le Chatelier’s principle. A catalyst only gets you to the ceiling faster; it never moves it.',
  'pr.shift.cap': 'Three molecules become one, and heat is given off. Solid line: the pressure you picked.',

  'pr.inerts.title': 'Gas that only takes up room',
  'pr.inerts.s1': 'Inerts are gases that do not react, such as argon in a feed. They still take part of the pressure.',
  'pr.inerts.s2': 'At the same total pressure the reactants then have lower partial pressures. For a reaction that makes fewer molecules, that lowers the ceiling.',
  'pr.inerts.s3': 'Keep two percentages apart. Conversion is the share of the limiting feed that reacted; the mole fraction is the product’s share of the gas that leaves. Inerts lower both.',
  'pr.inerts.cap': 'The demo converter at {P} bar and {T} °C with argon in the feed.',

  'pr.excess.title': 'More of one reactant',
  'pr.excess.s1': 'Feed more of the cheaper reactant and the other one is pushed further toward product.',
  'pr.excess.s2': 'The extra comes out unreacted, so a plant separates it and sends it back. Watch the two conversions move apart.',
  'pr.excess.s3': 'Analysers often take the water out before they read a gas. A percentage on a dry basis is counted without the water.',
  'pr.excess.cap': 'The demo converter at {P} bar and {T} °C: hydrogen per carbon monoxide.',

  'pr.bed.title': 'A bed that heats itself',
  'pr.bed.s1': 'In an insulated catalyst bed the heat of reaction warms the gas. On a chart of conversion against temperature, the gas climbs a straight line as it reacts.',
  'pr.bed.s2': 'It stops where that line meets the ceiling. To go further, cool the gas and send it through another bed: each bed climbs again, like a staircase.',
  'pr.bed.s3': 'Below its light-off temperature the catalyst is asleep; too hot and it sinters, and is ruined. A reaction that takes heat in cools its own bed, so its gas is heated between beds.',
  'pr.bed.cap': 'One insulated bed of the demo converter at {P} bar. Shaded: where the catalyst is asleep or sinters.',

  'pr.kp.title': 'K written with pressures',
  'pr.kp.s1': 'For a gas reaction, K can be written with partial pressures in bar: products on top, reactants below, each to the power of its number in the equation. That is Kp.',
  'pr.kp.s2': 'At one temperature Kp has one value. Change the pressure and the partial pressures change, but they always rearrange so that Kp stays the same.',
  'pr.kp.s3': 'Work Kp out from the gas and compare it with the data tables at the same temperature. If a book disagrees, find out which temperature and which data it used.',
  'pr.kp.f': 'Kp = p(CH₃OH) ÷ (p(CO) × p(H₂)²)',
  'pr.kp.cap': 'The demo converter at equilibrium, {T} °C.',

  // ---- demo controls ----
  'pr.ctl.night': 'Inlet', 'pr.ctl.gas': 'Gas', 'pr.ctl.kg': 'Mass', 'pr.ctl.co_in': 'CO in, kmol', 'pr.ctl.o2_in': 'O₂ in, kmol', 'pr.ctl.excess': 'Excess air',
  'pr.ctl.fuel': 'Fuel', 'pr.ctl.o2_kg': 'Oxygen', 'pr.ctl.reaction': 'Reaction', 'pr.ctl.kmol': 'kmol/h', 'pr.ctl.gas_out': 'Gas out', 'pr.ctl.road': 'Road',
  'pr.ctl.area': 'Area', 'pr.ctl.TK': 'Temperature', 'pr.ctl.P': 'Pressure', 'pr.ctl.T': 'Temperature', 'pr.ctl.side': 'Start with', 'pr.ctl.inert': 'Argon in feed',
  'pr.ctl.ratio': 'H₂ per CO', 'pr.ctl.tin': 'Gas in',
  'pr.stop.night.0': 'Hot', 'pr.stop.night.1': 'Warm', 'pr.stop.night.2': 'Cool',
  'pr.stop.road.two': 'Two steps', 'pr.stop.road.one': 'One step',
  'pr.stop.side.feed': 'CO and H₂', 'pr.stop.side.product': 'Methanol',

  // ---- demo readouts ----
  'pr.read.temp_reactor': 'Reactor', 'pr.read.conversion_eq': 'Ceiling (conversion)', 'pr.read.mass_of': 'Mass of {sp}', 'pr.read.molar_mass': 'Molar mass', 'pr.read.amount_of': 'Amount of {sp}',
  'pr.read.mol_in': 'Moles in', 'pr.read.mol_out': 'Moles out', 'pr.read.mass_in': 'Mass in', 'pr.read.mass_out': 'Mass out', 'pr.read.left_of': '{sp} left over',
  'pr.read.o2_needed': 'O₂ the flame needs', 'pr.read.air_fed': 'Air fed', 'pr.read.frac_of': '{sp} in the gas out', 'pr.read.flue_of': '{sp} out',
  'pr.read.o2_used': 'O₂ used', 'pr.read.made_of': '{sp} made', 'pr.read.left_of_kg': '{sp} left over', 'pr.read.dh': 'ΔH', 'pr.read.feed_of': '{sp} reacting',
  'pr.read.heat_out': 'Heat given off', 'pr.read.heat_in': 'Heat taken in', 'pr.read.gas_in': 'Gas in', 'pr.read.gas_out': 'Gas out', 'pr.read.duty': 'Duty',
  'pr.read.steam': 'Steam at {bar} bar', 'pr.read.gas_per_fuel': 'Gas per kmol of fuel', 'pr.read.flame_T': 'Flame', 'pr.read.step1': 'ΔH₁', 'pr.read.step2': 'ΔH₂',
  'pr.read.sum': 'ΔH₁ + ΔH₂', 'pr.read.direct': 'ΔH in one step', 'pr.read.moved': 'Heat moved', 'pr.read.hot_out': 'Hot side out', 'pr.read.cold_out': 'Cold side out',
  'pr.read.approach': 'Approach', 'pr.read.dh_open': 'ΔH, open', 'pr.read.dn_gas': 'Δn of gas', 'pr.read.du_sealed': 'ΔU, sealed', 'pr.read.tds': 'T × ΔS',
  'pr.read.dg': 'ΔG', 'pr.read.turns': 'ΔG turns negative at', 'pr.read.pressure': 'Pressure', 'pr.read.end_of': '{sp} at the end', 'pr.read.conversion_of': '{sp} conversion',
  'pr.read.p_abs': 'Total, absolute', 'pr.read.p_gauge': 'On a gauge', 'pr.read.p_of': '{sp}', 'pr.read.frac_out': '{sp} in the gas out',
  'pr.read.bed_in': 'Gas in', 'pr.read.bed_out': 'Gas out', 'pr.read.kp_from_p': 'Kp from the gas', 'pr.read.kp_table': 'K from the data tables',

  // ---- picture labels ----
  'pr.axis.T': 'Temperature', 'pr.axis.TK': 'Temperature', 'pr.axis.X': 'Conversion', 'pr.axis.along': 'Along the exchanger', 'pr.axis.excess': 'Excess air',
  'pr.axis.dG': 'ΔG', 'pr.axis.energy': 'Energy', 'pr.axis.inert': 'Argon in the feed', 'pr.axis.ratio': 'H₂ per CO',
  'pr.ser.ceiling': 'ceiling', 'pr.ser.gas': 'gas', 'pr.ser.steam_side': 'boiling water', 'pr.ser.flame': 'flame', 'pr.ser.hot': 'hot gas', 'pr.ser.cold': 'cold air',
  'pr.ser.co_conv': 'CO conversion', 'pr.ser.bed_line': 'the bed',
  'pr.pt.converter': 'converter',
  'pr.box.in': 'In', 'pr.box.out': 'Out', 'pr.box.fuel_air': 'Fuel and oxygen', 'pr.box.flue': 'Gas out', 'pr.box.start': 'Start', 'pr.box.end': 'At equilibrium',
  'pr.bar.air': 'Air in', 'pr.bar.flue': 'Gas out', 'pr.bar.total': 'Total',
  'pr.lvl.reactants': 'reactants', 'pr.lvl.products': 'products', 'pr.lvl.open': 'open burner', 'pr.lvl.sealed': 'sealed bomb',
  'pr.band.asleep': 'asleep', 'pr.band.sinter': 'sinters',
  'pr.unit.shares': 'shares',
};
