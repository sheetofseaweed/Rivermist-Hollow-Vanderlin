import { Box, Button, NoticeBox, Section } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../../backend';
import { SpellSprite, toStates } from './common';
import { slotTag } from './helpers';
import type { Data, SpellInfo } from './types';

const PreparedRow = (props: {
  spell: SpellInfo;
  prepared: BooleanLike;
  canPrepare: BooleanLike;
  blockReason: string | null;
  onToggle: (path: string, state: boolean) => void;
}) => {
  const { spell, prepared, canPrepare, blockReason, onToggle } = props;
  const tag = slotTag(spell.slotLevel);
  return (
    <Box
      className={`SpellBook__prepRow ${prepared ? 'SpellBook__prepRow--on' : ''}`}
    >
      <Box className="SpellBook__prepIcon">
        <SpellSprite icon={spell.icon} iconState={spell.iconState} size={2} />
      </Box>
      <Box className="SpellBook__prepText">
        <Box>
          <Box
            as="span"
            className="SpellBook__spellName"
            color={spell.heretical ? 'bad' : undefined}
          >
            {spell.name}
          </Box>
          {!!tag && (
            <Box as="span" className="SpellBook__tag">
              {tag}
            </Box>
          )}
          {!!spell.heretical && (
            <Box as="span" className="SpellBook__tag SpellBook__tag--bad">
              Forbidden
            </Box>
          )}
        </Box>
        <Box className="SpellBook__prepDesc">{spell.desc}</Box>
      </Box>
      <Button.Checkbox
        checked={prepared}
        disabled={!canPrepare}
        tooltip={blockReason}
        onClick={() => onToggle(spell.path, !prepared)}
      >
        Prepared
      </Button.Checkbox>
    </Box>
  );
};

export const PreparedPage = () => {
  const { act, data } = useBackend<Data>();
  const {
    spells = [],
    spellStates: rawStates,
    preparedCount = 0,
    maxPrepared = 0,
    canPrepare,
    bookAtHand,
    inCombatMode,
  } = data;

  const spellStates = toStates(rawStates);
  const blockReason = canPrepare
    ? null
    : inCombatMode
      ? 'I must leave combat mode to prepare spells'
      : !bookAtHand
        ? 'My grimoire must be at hand'
        : null;

  // The static list is already sorted, so rows stay put while toggling.
  const preparable = spells.filter((spell) => {
    const state = spellStates[spell.path];
    return !!state?.known && !!state.needsPreparation;
  });

  return (
    <Section
      title={`Prepared ${preparedCount} / ${maxPrepared}`}
      fill
      scrollable
      className="SpellBook__prepared"
    >
      <Box className="SpellBook__noticeSlot">
        {!!blockReason && <NoticeBox>{blockReason}</NoticeBox>}
      </Box>
      {preparable.length === 0 && (
        <Box color="label" italic>
          None of my known spells needs preparing.
        </Box>
      )}
      {preparable.map((spell) => (
        <PreparedRow
          key={spell.path}
          spell={spell}
          prepared={spellStates[spell.path].prepared}
          canPrepare={canPrepare}
          blockReason={blockReason}
          onToggle={(path, state) => act('prepare_spell', { path, state })}
        />
      ))}
    </Section>
  );
};
