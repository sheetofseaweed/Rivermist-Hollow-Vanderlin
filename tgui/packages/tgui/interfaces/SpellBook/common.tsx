import { type ReactNode, useMemo } from 'react';
import { DmIcon, Icon } from 'tgui-core/components';

import type { SpellInfo, SpellState } from './types';

// Path to spell lookup; the list is static data, so it is built once per open.
export const useCatalogue = (spells: SpellInfo[]) =>
  useMemo(() => new Map(spells.map((spell) => [spell.path, spell])), [spells]);

const NO_STATES: Record<string, SpellState> = {};

// An empty DM list arrives as an array, so treat any array as no states.
export const toStates = (
  raw: Record<string, SpellState> | unknown[] | null | undefined,
) => (!raw || Array.isArray(raw) ? NO_STATES : raw);

export const SpellSprite = (props: {
  icon: string;
  iconState: string;
  size: number;
}) => {
  const { icon, iconState, size } = props;
  if (!icon || !iconState) {
    return <Icon name="wand-magic-sparkles" size={size * 0.7} color="label" />;
  }
  return (
    <DmIcon
      fallback={
        <Icon name="wand-magic-sparkles" size={size * 0.7} color="label" />
      }
      icon={icon}
      icon_state={iconState}
      height={size}
      width={size}
    />
  );
};

export const FORM_WARNINGS: Record<string, ReactNode> = {
  Death: (
    <>
      The Divine Pantheon frowns upon Death magic, and I should expect great
      scrutiny when I wield it. Certain spells of this form are heretical under
      The Ten; if they are recognised, I may face excommunication or execution.
    </>
  ),
  Hemomancy: (
    <>
      The Divine Pantheon holds Hemomancy to be heresy, and even The Four frown
      upon it. Without proper instruction it will be inefficient and possibly
      dangerous for me.
    </>
  ),
};
