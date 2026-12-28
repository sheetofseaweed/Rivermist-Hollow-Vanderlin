import type { ReactNode } from 'react';
import { Box, Button, Icon, Section } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { FORM_WARNINGS, SpellSprite } from './common';
import {
  type BlockerContext,
  blockerLabel,
  blockerMissing,
  blockerReason,
  heldText,
  plural,
  rankName,
  slotName,
  slotTag,
  spellName,
} from './helpers';
import type { SpellInfo, SpellState, Track } from './types';

// Codes the checklist names itself; any other code is listed as it comes.
const KNOWN_CODES = [
  'tradition',
  'slot',
  'prerequisite',
  'rank',
  'form_points',
  'technique_points',
];

const FORGET_HINT =
  'Once per long rest I can forget one spell I studied. Its points come free again in the same form and technique.';

type Check = { key: string; ok: boolean; text: ReactNode };

const freeText = (track: Track | undefined, cost: number, name: string) => {
  const free = track?.free ?? 0;
  const level = track?.level ?? 0;
  const base = `${plural(cost, `free ${name} point`)}: ${free} of ${level} free`;
  if (free === 0 && level > 0) return `${base}; my known spells hold them all`;
  return base;
};

const buildChecks = (
  spell: SpellInfo,
  state: SpellState,
  ctx: BlockerContext,
  formTrack: Track | undefined,
  techniqueTrack: Track | undefined,
) => {
  const blocked = (code: string) =>
    state.blockers.some((blocker) => blocker.code === code);
  const checks: Check[] = [];
  if (spell.rank > 0) {
    const held = formTrack?.rank ?? rankName(ctx.ranks, 0);
    const later =
      !blocked('rank') && (formTrack?.level ?? 0) < spell.rank
        ? ', reached once I place my unspent points'
        : '';
    checks.push({
      key: 'rank',
      ok: !blocked('rank'),
      text: `${rankName(ctx.ranks, spell.rank)} in ${spell.form}; I am ${held}${later}`,
    });
  }
  if (state.formCost > 0) {
    checks.push({
      key: 'form',
      ok: !blocked('form_points'),
      text: freeText(formTrack, state.formCost, spell.form),
    });
  }
  if (spell.technique && state.techniqueCost > 0) {
    checks.push({
      key: 'technique',
      ok: !blocked('technique_points'),
      text: freeText(techniqueTrack, state.techniqueCost, spell.technique),
    });
  }
  for (const path of spell.prerequisites) {
    checks.push({
      key: `pre-${path}`,
      ok: !!ctx.spellStates[path]?.known,
      text: `I know ${spellName(ctx, path)}`,
    });
  }
  checks.push({
    key: 'tradition',
    ok: !blocked('tradition'),
    text: blocked('tradition')
      ? `Outside my traditions (${spell.traditions})`
      : `Within my traditions (${spell.traditions})`,
  });
  if ((spell.slotLevel !== null && spell.slotLevel > 0) || blocked('slot')) {
    const highest =
      ctx.highestSlot === null
        ? ''
        : `; my highest is level ${ctx.highestSlot}`;
    checks.push({
      key: 'slot',
      ok: !blocked('slot'),
      text: `A ${slotName(spell.slotLevel)} slot${highest}`,
    });
  }
  state.blockers
    .filter((blocker) => !KNOWN_CODES.includes(blocker.code))
    .forEach((blocker, index) => {
      checks.push({
        key: `other-${blocker.code}-${index}`,
        ok: false,
        text: blockerReason(blocker, spell, ctx),
      });
    });
  return checks;
};

// What Learn will place and hold, or what is still missing.
const LearnSummary = (props: {
  spell: SpellInfo;
  state: SpellState;
  ctx: BlockerContext;
  usesPreparation: BooleanLike;
}) => {
  const { spell, state, ctx, usesPreparation } = props;
  if (state.known) {
    return (
      <>
        <Box>I know it. It holds {heldText(spell, state)}.</Box>
        {!!usesPreparation && !!state.needsPreparation && (
          <Box color={state.prepared ? 'good' : 'label'}>
            {state.prepared ? 'It is prepared.' : 'It is not prepared.'}
          </Box>
        )}
      </>
    );
  }
  if (state.blockers.length > 0) {
    return (
      <Box color="bad">
        Missing:{' '}
        {state.blockers
          .map((blocker) => blockerMissing(blocker, spell, ctx))
          .join('; ')}
        .
      </Box>
    );
  }
  const places: string[] = [];
  if (state.investForm > 0) {
    places.push(
      `${plural(state.investForm, 'unspent form point')} in ${spell.form}`,
    );
  }
  if (state.investTechnique > 0) {
    places.push(
      `${plural(state.investTechnique, 'unspent technique point')} in ${spell.technique}`,
    );
  }
  return (
    <>
      {places.length > 0 && (
        <Box color="average">Places {places.join(' and ')}.</Box>
      )}
      <Box>Holds {heldText(spell, state)}.</Box>
    </>
  );
};

const ActionButton = (props: {
  spell: SpellInfo;
  state: SpellState;
  ctx: BlockerContext;
  unlearnMode: BooleanLike;
  onLearn: (path: string) => void;
  onUnlearn: (path: string) => void;
  onForget: (path: string) => void;
}) => {
  const { spell, state, ctx, unlearnMode, onLearn, onUnlearn, onForget } =
    props;
  if (state.known && unlearnMode) {
    return (
      <Button.Confirm
        fluid
        color="bad"
        icon="eraser"
        className="SpellBook__action"
        confirmContent="Unlearn it?"
        onClick={() => onUnlearn(spell.path)}
      >
        Unlearn
      </Button.Confirm>
    );
  }
  // The key drops a pending confirm when another spell is chosen.
  if (state.known && (state.canForget || state.forgetReason)) {
    return (
      <Button.Confirm
        key={spell.path}
        fluid
        icon="eraser"
        disabled={!state.canForget}
        className="SpellBook__action"
        confirmContent="Forget it?"
        tooltip={state.forgetReason || FORGET_HINT}
        onClick={() => onForget(spell.path)}
      >
        Forget
      </Button.Confirm>
    );
  }
  if (state.known) {
    return (
      <Button fluid disabled icon="check" className="SpellBook__action">
        Known
      </Button>
    );
  }
  const first = state.blockers[0];
  return (
    <Button
      fluid
      icon={first ? 'lock' : 'book-open'}
      disabled={!!first}
      className="SpellBook__action SpellBook__action--learn"
      tooltip={first ? blockerReason(first, spell, ctx) : undefined}
      onClick={() => onLearn(spell.path)}
    >
      {first ? blockerLabel(first, spell, ctx) : 'Learn'}
    </Button>
  );
};

export const SpellDetail = (props: {
  spell: SpellInfo | undefined;
  state: SpellState | undefined;
  ctx: BlockerContext;
  formTrack: Track | undefined;
  techniqueTrack: Track | undefined;
  unlearnMode: BooleanLike;
  usesPreparation: BooleanLike;
  onLearn: (path: string) => void;
  onUnlearn: (path: string) => void;
  onForget: (path: string) => void;
}) => {
  const {
    spell,
    state,
    ctx,
    formTrack,
    techniqueTrack,
    unlearnMode,
    usesPreparation,
    onLearn,
    onUnlearn,
    onForget,
  } = props;
  if (!spell || !state) {
    return (
      <Section fill title="Spell" className="SpellBook__detail">
        <Box className="SpellBook__empty">
          <Icon name="book-open" size={3} mb={1} />
          <Box>I choose a spell to read about it.</Box>
        </Box>
      </Section>
    );
  }
  const checks = state.known
    ? []
    : buildChecks(spell, state, ctx, formTrack, techniqueTrack);
  const warning = FORM_WARNINGS[spell.form];
  const line = [
    slotTag(spell.slotLevel) ?? 'No level',
    spell.form,
    spell.technique ?? 'No technique',
    spell.traditions,
  ].join(' · ');

  return (
    <Section fill title="Spell" className="SpellBook__detail">
      <Box className="SpellBook__detailBody">
        <Box className="SpellBook__detailHead">
          <Box className="SpellBook__detailIcon">
            <SpellSprite
              icon={spell.icon}
              iconState={spell.iconState}
              size={4}
            />
          </Box>
          <Box className="SpellBook__detailTitle">
            <Box className="SpellBook__spellName">{spell.name}</Box>
            <Box className="SpellBook__detailLine">{line}</Box>
          </Box>
        </Box>
        <Box className="SpellBook__detailScroll">
          {(!!spell.concentration || !!spell.heretical) && (
            <Box className="SpellBook__marks">
              {!!spell.concentration && (
                <Box as="span" className="SpellBook__mark">
                  <Icon name="brain" mr={0.5} />
                  Concentration
                </Box>
              )}
              {!!spell.heretical && (
                <Box as="span" className="SpellBook__mark SpellBook__mark--bad">
                  <Icon name="skull" mr={0.5} />
                  Heretical
                </Box>
              )}
            </Box>
          )}
          <Box className="SpellBook__desc">{spell.desc}</Box>
          {!!warning && <Box className="SpellBook__warning">{warning}</Box>}
          {checks.length > 0 && (
            <>
              <Box className="SpellBook__subHead">To learn</Box>
              {checks.map((check) => (
                <Box
                  key={check.key}
                  className={`SpellBook__check ${check.ok ? 'SpellBook__check--ok' : 'SpellBook__check--no'}`}
                >
                  <Icon name={check.ok ? 'check' : 'xmark'} mr={1} />
                  {check.text}
                </Box>
              ))}
            </>
          )}
        </Box>
        <Box className="SpellBook__detailFoot">
          <Box className="SpellBook__summary">
            <LearnSummary
              spell={spell}
              state={state}
              ctx={ctx}
              usesPreparation={usesPreparation}
            />
          </Box>
          <ActionButton
            spell={spell}
            state={state}
            ctx={ctx}
            unlearnMode={unlearnMode}
            onLearn={onLearn}
            onUnlearn={onUnlearn}
            onForget={onForget}
          />
        </Box>
      </Box>
    </Section>
  );
};
