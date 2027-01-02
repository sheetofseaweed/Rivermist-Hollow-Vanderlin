import type { ReactNode } from 'react';
import { Box, Button, Icon, Section, Tooltip } from 'tgui-core/components';

import {
  CASTING_STAT_HINT,
  castingStatText,
  formatModifiers,
  ladderText,
  longRestText,
  plural,
  shortRestText,
  slotsNowText,
} from './helpers';
import type { SlotInfo, Track } from './types';

// Past this many placed points a row shows counts instead of pips.
const MAX_PIPS = 8;

const Fact = (props: { label: string; children: ReactNode }) => (
  <Box className="SpellBook__fact">
    <Box as="span" className="SpellBook__factLabel">
      {props.label}
    </Box>
    {props.children}
  </Box>
);

const SlotFacts = (props: { info: SlotInfo }) => {
  const { info } = props;
  const stat = castingStatText(info);
  const nextLevel = info.nextLevel
    ? `Level ${info.nextLevel}: ${ladderText(info.nextMaximum)}`
    : 'None, the ladder is complete';
  return (
    <>
      <Fact label="Class">
        {info.archetype}, level {info.level}
      </Fact>
      <Fact label="Skill">
        {info.skillName} {info.skillValue} ({info.rankName})
      </Fact>
      {!!stat && (
        <Tooltip content={CASTING_STAT_HINT}>
          <Box className="SpellBook__fact SpellBook__fact--hint">
            <Box as="span" className="SpellBook__factLabel">
              Casting
            </Box>
            {stat} <Icon name="circle-question" color="label" />
          </Box>
        </Tooltip>
      )}
      {info.hasLadder ? (
        <Tooltip content={`Next: ${nextLevel}`}>
          <Box className="SpellBook__fact SpellBook__fact--hint">
            <Box as="span" className="SpellBook__factLabel">
              Slots
            </Box>
            {slotsNowText(info)}
          </Box>
        </Tooltip>
      ) : (
        <Fact label="Powers">follow my level</Fact>
      )}
      {!!info.hasLadder && !!info.pactLevel && (
        <Fact label="Pact">
          level {info.pactLevel}, every slot refills on a short rest
        </Fact>
      )}
      <Fact label="Short rest">{shortRestText(info)}</Fact>
      <Fact label="Long rest">{longRestText(info.longRestReady)}</Fact>
      {info.pools.map((pool) => (
        <Fact key={pool.name} label={pool.name}>
          {pool.current} / {pool.max}, by a {pool.rest}
        </Fact>
      ))}
    </>
  );
};

// Points earned beyond rank, and the slot levels cast toward the next milestone.
const EarnedFact = (props: {
  technique: number;
  techniqueCap: number;
  slotLevelsCast: number;
  nextMilestone: number | null;
}) => {
  const { technique, techniqueCap, slotLevelsCast, nextMilestone } = props;
  const tip = (
    <>
      <Box>
        Beyond my casting ranks I have earned {technique} of at most{' '}
        {plural(techniqueCap, 'technique point')}.
      </Box>
      <Box>
        {nextMilestone === null
          ? 'No casting milestone is left to reach.'
          : `I have cast ${plural(slotLevelsCast, 'slot level')}; the next milestone comes at ${nextMilestone}.`}
      </Box>
    </>
  );
  return (
    <Tooltip content={tip}>
      <Box className="SpellBook__fact SpellBook__fact--hint">
        <Box as="span" className="SpellBook__factLabel">
          Earned
        </Box>
        {technique}/{techniqueCap} technique
        {nextMilestone !== null && `, cast ${slotLevelsCast}/${nextMilestone}`}
      </Box>
    </Tooltip>
  );
};

// One pip per placed point: filled when a known spell holds it, glowing when free.
const Pips = (props: { level: number; free: number }) => {
  const { level, free } = props;
  const held = Math.max(0, level - free);
  if (level <= 0) {
    return (
      <Box className="SpellBook__pips SpellBook__pips--none">no points</Box>
    );
  }
  if (level > MAX_PIPS) {
    return (
      <Box className="SpellBook__pips">
        {held} held, <span className="SpellBook__freeCount">{free} free</span>
      </Box>
    );
  }
  const pips: ReactNode[] = [];
  for (let i = 0; i < level; i++) {
    pips.push(
      <span
        key={i}
        className={`SpellBook__pip ${i < held ? 'SpellBook__pip--held' : 'SpellBook__pip--free'}`}
      />,
    );
  }
  return <Box className="SpellBook__pips">{pips}</Box>;
};

const TrackRow = (props: {
  track: Track;
  kind: 'form' | 'technique';
  selected: boolean;
  unspent: number;
  onSelect: (id: string) => void;
  onInvest: (id: string) => void;
}) => {
  const { track, kind, selected, unspent, onSelect, onInvest } = props;
  const modifiers = formatModifiers(track.modifiers);
  const tip = (
    <>
      <Box>
        {track.name}: {track.rank}, {plural(track.level, 'point')} placed,{' '}
        {track.free} free.
      </Box>
      {!!modifiers && <Box color="average">Gear: {modifiers}</Box>}
      <Box color="label">
        {selected
          ? 'Click to show every spell.'
          : `Click to show only ${track.name} spells.`}
      </Box>
    </>
  );
  return (
    <Box className="SpellBook__track">
      <Button
        className="SpellBook__trackMain"
        selected={selected}
        tooltip={tip}
        tooltipPosition="right"
        onClick={() => onSelect(track.id)}
      >
        <Box className="SpellBook__trackHead">
          <Box as="span" className="SpellBook__trackName">
            {track.name}
          </Box>
          <Box as="span" className="SpellBook__trackRank">
            {track.rank}
          </Box>
          {!!modifiers && <Icon name="gem" color="average" ml={0.5} />}
        </Box>
        <Pips level={track.level} free={track.free} />
      </Button>
      <Button
        className="SpellBook__plus"
        icon="plus"
        disabled={unspent < 1}
        tooltip={
          unspent < 1
            ? `I have no unspent ${kind} points`
            : `Place one unspent ${kind} point in ${track.name}`
        }
        onClick={() => onInvest(track.id)}
      />
    </Box>
  );
};

const PoolCount = (props: { label: string; amount: number }) => (
  <Box
    className={`SpellBook__pool ${props.amount > 0 ? 'SpellBook__pool--some' : ''}`}
  >
    <Box className="SpellBook__poolNumber">{props.amount}</Box>
    <Box className="SpellBook__poolLabel">{props.label}</Box>
  </Box>
);

export const CraftRail = (props: {
  tradition: string | null | undefined;
  slotInfo: SlotInfo | null | undefined;
  bonusTechnique: number;
  bonusTechniqueCap: number;
  slotLevelsCast: number;
  nextMilestone: number | null;
  unspentFormPoints: number;
  unspentTechniquePoints: number;
  formRows: Track[];
  techniqueRows: Track[];
  selectedForm: string | null;
  selectedTechnique: string | null;
  onSelectForm: (id: string | null) => void;
  onSelectTechnique: (id: string | null) => void;
  onInvestForm: (id: string) => void;
  onInvestTechnique: (id: string) => void;
}) => {
  const {
    tradition,
    slotInfo,
    bonusTechnique,
    bonusTechniqueCap,
    slotLevelsCast,
    nextMilestone,
    unspentFormPoints,
    unspentTechniquePoints,
    formRows,
    techniqueRows,
    selectedForm,
    selectedTechnique,
    onSelectForm,
    onSelectTechnique,
    onInvestForm,
    onInvestTechnique,
  } = props;
  return (
    <Section title="My craft" fill scrollable className="SpellBook__rail">
      {!!tradition && <Fact label="Tradition">{tradition}</Fact>}
      {!!slotInfo && <SlotFacts info={slotInfo} />}
      <EarnedFact
        technique={bonusTechnique}
        techniqueCap={bonusTechniqueCap}
        slotLevelsCast={slotLevelsCast}
        nextMilestone={nextMilestone}
      />
      <Box className="SpellBook__pools">
        <PoolCount label="form points" amount={unspentFormPoints} />
        <PoolCount label="technique points" amount={unspentTechniquePoints} />
      </Box>
      <Box className="SpellBook__railHead">
        Forms
        <Button
          className="SpellBook__all"
          compact
          selected={selectedForm === null}
          onClick={() => onSelectForm(null)}
        >
          All
        </Button>
      </Box>
      {formRows.map((track) => (
        <TrackRow
          key={track.id}
          track={track}
          kind="form"
          selected={selectedForm === track.id}
          unspent={unspentFormPoints}
          onSelect={(id) => onSelectForm(selectedForm === id ? null : id)}
          onInvest={onInvestForm}
        />
      ))}
      <Box className="SpellBook__railHead">Techniques</Box>
      {techniqueRows.map((track) => (
        <TrackRow
          key={track.id}
          track={track}
          kind="technique"
          selected={selectedTechnique === track.id}
          unspent={unspentTechniquePoints}
          onSelect={(id) =>
            onSelectTechnique(selectedTechnique === id ? null : id)
          }
          onInvest={onInvestTechnique}
        />
      ))}
    </Section>
  );
};
