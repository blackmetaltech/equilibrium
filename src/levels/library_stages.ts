// The Chemical Library stages (one per chemical the Library can make that no campaign job already makes). They are registered with the other
// levels (levelInfo, goals, verdicts, solver and naive all work) but sit after the campaign and the Career incidents, in chapter -1: the Works Map
// never shows them (godot/ui/works_map.gd only numbers L<nn> ids), they are opened from the Library (src/library, the `library` query).
import type { LevelSpec } from './spec';
import { LIB_ETHYL_ACETATE } from './lib_ethyl_acetate';
import { LIB_STYRENE } from './lib_styrene';
import { LIB_DME } from './lib_dme';
import { LIB_CYCLOHEXANE } from './lib_cyclohexane';
import { LIB_ETHYLBENZENE } from './lib_ethylbenzene';
import { LIB_PROPYLENE } from './lib_propylene';
import { LIB_ETHYLENE } from './lib_ethylene';
import { LIB_ISOBUTENE } from './lib_isobutene';

export const LIB_CHAPTER = -1;
export const LIB_SPECS: LevelSpec[] = [LIB_ETHYL_ACETATE, LIB_STYRENE, LIB_DME, LIB_CYCLOHEXANE, LIB_ETHYLBENZENE, LIB_PROPYLENE, LIB_ETHYLENE, LIB_ISOBUTENE];
