import type { BooleanLike } from 'tgui-core/react';

import type {
  Blocker,
  Modifiers,
  Rank,
  SlotInfo,
  SpellInfo,
  SpellState,
  TileState,
} from './types';

// What blocker texts need beyond the spell itself.
export type BlockerContext = {
  ranks: Rank[];
  catalogue: Map<string, SpellInfo>;
  spellStates: Record<string, SpellState>;
  highestSlot: number | null;
};

export const plural = (count: number, word: string) =>
  `${count} ${word}${count === 1 ? '' : 's'}`;

// "2 form points", or "more form points" when the number is not given.
const countOf = (missing: number | undefined, word: string) =>
  typeof missing === 'number' ? plural(missing, word) : `more ${word}s`;

export const rankName = (ranks: Rank[], level: number) =>
  ranks.find((rank) => rank.level === level)?.name ?? `level ${level}`;

export const slotName = (level: number | null | undefined) =>
  level === 0 ? 'cantrip' : `level ${level ?? '?'}`;

export const slotHeading = (level: number | null) => {
  if (level === null) return 'Without a level';
  return level === 0 ? 'Cantrips' : `Level ${level}`;
};

export const slotTag = (level: number | null) => {
  if (level === null) return null;
  return level === 0 ? 'Cantrip' : `Level ${level}`;
};

export const spellName = (ctx: BlockerContext, path: string) =>
  ctx.catalogue.get(path)?.name ?? path;

// Names of the prerequisites I do not know yet.
export const unknownPrerequisites = (ctx: BlockerContext, spell: SpellInfo) =>
  spell.prerequisites
    .filter((path) => !ctx.spellStates[path]?.known)
    .map((path) => spellName(ctx, path));

export const tileState = (state: SpellState): TileState => {
  if (state.known) return 'known';
  if (state.blockers.length > 0) return 'locked';
  if (state.investForm + state.investTechnique > 0) return 'invest';
  return 'ready';
};

// Short text for the Learn button and tile marks.
export const blockerLabel = (
  blocker: Blocker,
  spell: SpellInfo,
  ctx: BlockerContext,
) => {
  switch (blocker.code) {
    case 'tradition':
      return 'Outside my traditions';
    case 'slot':
      return `No ${slotName(blocker.missing ?? spell.slotLevel)} slot`;
    case 'prerequisite':
      return `Needs ${unknownPrerequisites(ctx, spell).join(', ') || 'a prerequisite'} first`;
    case 'rank':
      return `Needs ${rankName(ctx.ranks, spell.rank)} ${spell.form}`;
    case 'form_points':
      return `Short ${countOf(blocker.missing, 'form point')}`;
    case 'technique_points':
      return `Short ${countOf(blocker.missing, 'technique point')}`;
    default:
      return `Blocked: ${blocker.code}`;
  }
};

// A full sentence in my own voice, for tooltips.
export const blockerReason = (
  blocker: Blocker,
  spell: SpellInfo,
  ctx: BlockerContext,
) => {
  switch (blocker.code) {
    case 'tradition':
      return 'It lies outside my traditions, so this book cannot teach it. A teacher or a copied scroll can, for twice the points.';
    case 'slot': {
      const highest =
        ctx.highestSlot === null
          ? ''
          : `; my highest is level ${ctx.highestSlot}`;
      return `I hold no ${slotName(blocker.missing ?? spell.slotLevel)} slot${highest}.`;
    }
    case 'prerequisite':
      return `I must first know ${unknownPrerequisites(ctx, spell).join(', ') || 'another spell'}.`;
    case 'rank':
      return `My ${spell.form} rank is ${countOf(blocker.missing, 'level')} short of ${rankName(ctx.ranks, spell.rank)}, even with every unspent point placed.`;
    case 'form_points':
      return `I lack ${countOf(blocker.missing, 'free form point')}, even with every unspent point placed.`;
    case 'technique_points':
      return `I lack ${countOf(blocker.missing, 'technique point')} in ${spell.technique ?? 'its technique'}.`;
    default:
      return `Something holds me back (${blocker.code}).`;
  }
};

// One item of the "Missing:" line.
export const blockerMissing = (
  blocker: Blocker,
  spell: SpellInfo,
  ctx: BlockerContext,
) => {
  switch (blocker.code) {
    case 'tradition':
      return 'a teacher, as it lies outside my traditions';
    case 'slot':
      return `a ${slotName(blocker.missing ?? spell.slotLevel)} slot`;
    case 'prerequisite':
      return unknownPrerequisites(ctx, spell).join(', ') || 'a prerequisite';
    case 'rank':
      return `${countOf(blocker.missing, 'level')} of ${spell.form}`;
    case 'form_points':
      return countOf(blocker.missing, 'form point');
    case 'technique_points':
      return countOf(blocker.missing, 'technique point');
    default:
      return blocker.code;
  }
};

// "1 Fire point and 1 Destruction point", or "no points".
export const heldText = (spell: SpellInfo, state: SpellState) => {
  const parts: string[] = [];
  if (state.formCost > 0)
    parts.push(plural(state.formCost, `${spell.form} point`));
  if (state.techniqueCost > 0 && spell.technique) {
    parts.push(plural(state.techniqueCost, `${spell.technique} point`));
  }
  return parts.length > 0 ? parts.join(' and ') : 'no points';
};

const formatModifierPart = (label: string, multiplier: number) => {
  if (multiplier === 1) return null;
  const pct = Math.round((multiplier - 1) * 100);
  return `${pct > 0 ? '+' : ''}${pct}% ${label}`;
};

const formatModifierWhole = (label: string, amount: number) => {
  if (amount === 0) return null;
  return `${amount > 0 ? '+' : ''}${amount} ${label}`;
};

// Gear modifiers on a form or technique, or null when there are none.
export const formatModifiers = (modifiers: Modifiers | undefined) => {
  if (!modifiers) return null;
  const parts = [
    formatModifierPart('stamina cost', modifiers.cost),
    formatModifierPart('cast speed', modifiers.castSpeed),
    formatModifierWhole('magnitude', modifiers.magnitude),
  ].filter(Boolean);
  return parts.length > 0 ? parts.join(', ') : null;
};

// "L1 4, L2 3, L3 2" for a ladder row; levels without slots are skipped.
export const ladderText = (row: number[] | null | undefined) => {
  if (!row) return 'none';
  const parts = row
    .map((count, index) => (count > 0 ? `L${index + 1} ${count}` : null))
    .filter(Boolean);
  return parts.length ? parts.join(', ') : 'none';
};

// "L1 2/4, L2 1/3": slots left of each level held.
export const slotsNowText = (info: SlotInfo) =>
  info.maximum
    .map((max, index) =>
      max > 0 ? `L${index + 1} ${info.current[index]}/${max}` : null,
    )
    .filter(Boolean)
    .join(', ') || 'none';

export const shortRestText = (info: SlotInfo) => {
  if (info.unlimitedShortRests) {
    return info.pactRestIn ? `ready in ${info.pactRestIn}` : 'ready';
  }
  return `${info.shortRests} / ${info.shortRestsMax}`;
};

export const longRestText = (ready: BooleanLike) =>
  ready
    ? 'waiting for my next sleep'
    : 'comes with nightfall or when half my slots are spent';

const signedNumber = (amount: number) => `${amount < 0 ? '' : '+'}${amount}`;

// "Charisma 16 (+3)", or "Charisma 16 (+3; pools +2)" under a temporary bonus.
export const castingStatText = (info: SlotInfo) => {
  if (!info.castingStat) return null;
  const mod = info.castingModifier ?? 0;
  const pool = info.castingPoolModifier ?? mod;
  const value =
    typeof info.castingStatValue === 'number'
      ? ` ${info.castingStatValue}`
      : '';
  const poolPart = pool !== mod ? `; pools ${signedNumber(pool)}` : '';
  return `${info.castingStat}${value} (${signedNumber(mod)}${poolPart})`;
};

export const CASTING_STAT_HINT =
  "Each modifier point: 5% to spell damage, healing and duration, 1 charge in class pools. Every two points take 1 off a target's roll to resist. Pools and prepared spells ignore temporary bonuses.";
