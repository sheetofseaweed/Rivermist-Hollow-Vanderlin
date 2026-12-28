import type { BooleanLike } from 'tgui-core/react';

export type Act = (action: string, params?: Record<string, unknown>) => void;

export type Rank = { level: number; name: string };

export type SpellInfo = {
  path: string;
  name: string;
  desc: string;
  form: string;
  technique: string | null;
  // Form level needed: 0, 2, 4 or 6.
  rank: number;
  // 0 for cantrips, 1 to 5 for slot spells, null for spells without a level.
  slotLevel: number | null;
  traditions: string;
  icon: string;
  iconState: string;
  heretical: BooleanLike;
  concentration: BooleanLike;
  prerequisites: string[];
};

export type Modifiers = {
  cost: number;
  castSpeed: number;
  magnitude: number;
} | null;

export type Track = {
  id: string;
  name: string;
  level: number;
  rank: string;
  // Placed points no known spell holds.
  free: number;
  modifiers?: Modifiers;
};

export type Blocker = { code: string; missing?: number };

export type SpellState = {
  known: BooleanLike;
  prepared: BooleanLike;
  needsPreparation: BooleanLike;
  formCost: number;
  techniqueCost: number;
  investForm: number;
  investTechnique: number;
  blockers: Blocker[];
  // Only on spells I studied or hold from my role.
  canForget?: BooleanLike;
  // Why it cannot be forgotten now; null when it can.
  forgetReason?: string | null;
};

export type SlotPool = {
  name: string;
  current: number;
  max: number;
  rest: string;
};

export type SlotInfo = {
  archetype: string;
  hasLadder: BooleanLike;
  level: number;
  nextLevel: number | null;
  skillName: string;
  rank: number;
  rankName: string;
  skillValue: number;
  current: number[];
  maximum: number[];
  nextMaximum: number[] | null;
  pactLevel: number;
  shortRests: number;
  shortRestsMax: number;
  unlimitedShortRests: BooleanLike;
  // A long rest is waiting for the next sleep.
  longRestReady: BooleanLike;
  pactRestIn: string | null;
  pools: SlotPool[];
  castingStat?: string | null;
  castingStatValue?: number | null;
  castingModifier?: number;
  // The modifier without temporary bonuses; pools and the prepared count use it.
  castingPoolModifier?: number;
};

export type StaticData = {
  forms: string[];
  techniques: string[];
  ranks: Rank[];
  spells: SpellInfo[];
};

export type DynamicData = {
  unspentFormPoints: number;
  unspentTechniquePoints: number;
  formLevels: Track[];
  techniqueLevels: Track[];
  // An empty list arrives as [].
  spellStates: Record<string, SpellState> | [];
  highestSlot: number | null;
  // Technique points from everything but ranks and class levels, and their cap.
  bonusTechnique: number;
  bonusTechniqueCap: number;
  slotLevelsCast: number;
  // Slot levels cast that pay the next milestone; null when none is left.
  nextMilestone: number | null;
  // One studied spell may be forgotten per long rest.
  forgetReady: BooleanLike;
  tradition?: string | null;
  usesPreparation: BooleanLike;
  preparedCount: number;
  maxPrepared: number;
  canPrepare: BooleanLike;
  bookAtHand: BooleanLike;
  inCombatMode: BooleanLike;
  unlearnMode: BooleanLike;
  slotInfo?: SlotInfo | null;
};

export type Data = StaticData & DynamicData;

export type TileState = 'known' | 'ready' | 'invest' | 'locked';
