import { useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  Section,
  Tooltip,
} from 'tgui-core/components';

import { FORM_WARNINGS, SpellSprite } from './common';
import {
  type BlockerContext,
  blockerReason,
  slotHeading,
  tileState,
} from './helpers';
import type { SpellInfo, SpellState, TileState } from './types';

const STATE_MARK: Record<TileState, string> = {
  known: 'check',
  ready: 'star',
  invest: 'arrow-up',
  locked: 'lock',
};

const stateLine = (
  spell: SpellInfo,
  state: SpellState,
  ctx: BlockerContext,
) => {
  switch (tileState(state)) {
    case 'known':
      return state.needsPreparation
        ? state.prepared
          ? 'I know it, and it is prepared.'
          : 'I know it; it is not prepared.'
        : 'I know it.';
    case 'ready':
      return 'I can learn it now.';
    case 'invest':
      return 'I can learn it by placing unspent points.';
    default:
      return blockerReason(state.blockers[0], spell, ctx);
  }
};

const SpellTile = (props: {
  spell: SpellInfo;
  state: SpellState;
  selected: boolean;
  ctx: BlockerContext;
  onSelect: (path: string) => void;
}) => {
  const { spell, state, selected, ctx, onSelect } = props;
  const kind = tileState(state);
  return (
    <Button
      className={`SpellBook__tile SpellBook__tile--${kind} ${selected ? 'SpellBook__tile--selected' : ''}`}
      tooltip={
        <>
          <Box bold>{spell.name}</Box>
          <Box>{stateLine(spell, state, ctx)}</Box>
        </>
      }
      onClick={() => onSelect(spell.path)}
    >
      <Box className="SpellBook__tileIcon">
        <SpellSprite icon={spell.icon} iconState={spell.iconState} size={2} />
      </Box>
      <Box className="SpellBook__tileName">{spell.name}</Box>
      <Icon className="SpellBook__tileMark" name={STATE_MARK[kind]} />
    </Button>
  );
};

type Group = { level: number | null; spells: SpellInfo[] };

// The list arrives sorted by slot level, so runs of one level form the groups.
const groupBySlot = (spells: SpellInfo[]) => {
  const groups: Group[] = [];
  for (const spell of spells) {
    const last = groups[groups.length - 1];
    if (last && last.level === spell.slotLevel) {
      last.spells.push(spell);
    } else {
      groups.push({ level: spell.slotLevel, spells: [spell] });
    }
  }
  return groups;
};

export const Catalogue = (props: {
  spells: SpellInfo[];
  spellStates: Record<string, SpellState>;
  ctx: BlockerContext;
  techniques: string[];
  selectedForm: string | null;
  selectedTechnique: string | null;
  selectedPath: string | null;
  onSelectTechnique: (id: string | null) => void;
  onSelect: (path: string) => void;
}) => {
  const {
    spells,
    spellStates,
    ctx,
    techniques,
    selectedForm,
    selectedTechnique,
    selectedPath,
    onSelectTechnique,
    onSelect,
  } = props;
  const [search, setSearch] = useState('');
  const [learnableOnly, setLearnableOnly] = useState(false);

  const needle = search.trim().toLowerCase();
  const filtered = spells.filter((spell) => {
    const state = spellStates[spell.path];
    if (learnableOnly && (state.known || state.blockers.length > 0)) {
      return false;
    }
    return !needle || spell.name.toLowerCase().includes(needle);
  });
  const groups = groupBySlot(filtered);
  const warning = selectedForm ? FORM_WARNINGS[selectedForm] : undefined;

  return (
    <Section
      fill
      className="SpellBook__catalogue"
      title={selectedForm ? `${selectedForm} spells` : 'Every spell'}
    >
      <Box className="SpellBook__filters">
        <Input
          className="SpellBook__search"
          placeholder="Search by name"
          value={search}
          onChange={setSearch}
        />
        <Button.Checkbox
          checked={learnableOnly}
          onClick={() => setLearnableOnly(!learnableOnly)}
        >
          Can learn now
        </Button.Checkbox>
      </Box>
      <Box className="SpellBook__chips">
        <Button
          compact
          className="SpellBook__chip"
          selected={selectedTechnique === null}
          onClick={() => onSelectTechnique(null)}
        >
          Any technique
        </Button>
        {techniques.map((technique) => (
          <Button
            key={technique}
            compact
            className="SpellBook__chip"
            selected={selectedTechnique === technique}
            onClick={() =>
              onSelectTechnique(
                selectedTechnique === technique ? null : technique,
              )
            }
          >
            {technique}
          </Button>
        ))}
      </Box>
      {!!warning && (
        <Tooltip content={warning}>
          <Box className="SpellBook__warning">
            <Icon name="triangle-exclamation" mr={1} />A warning lies on{' '}
            {selectedForm} magic.
          </Box>
        </Tooltip>
      )}
      <Box className="SpellBook__grid">
        {groups.length === 0 && (
          <Box color="label" italic>
            No spell here matches.
          </Box>
        )}
        {groups.map((group) => (
          <Box key={String(group.level)} className="SpellBook__group">
            <Box className="SpellBook__groupHead">
              {slotHeading(group.level)}
            </Box>
            <Box className="SpellBook__tiles">
              {group.spells.map((spell) => (
                <SpellTile
                  key={spell.path}
                  spell={spell}
                  state={spellStates[spell.path]}
                  selected={selectedPath === spell.path}
                  ctx={ctx}
                  onSelect={onSelect}
                />
              ))}
            </Box>
          </Box>
        ))}
      </Box>
    </Section>
  );
};
