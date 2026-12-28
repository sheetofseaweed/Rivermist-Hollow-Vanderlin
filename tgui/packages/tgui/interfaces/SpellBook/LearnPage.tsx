import { useState } from 'react';
import { Stack } from 'tgui-core/components';

import { useBackend } from '../../backend';
import { Catalogue } from './Catalogue';
import { CraftRail } from './CraftRail';
import { toStates, useCatalogue } from './common';
import type { BlockerContext } from './helpers';
import { SpellDetail } from './SpellDetail';
import type { Data, Track } from './types';

// Tracks in the order of the static list, unlisted ones last.
const orderTracks = (tracks: Track[], order: string[]) =>
  [...tracks].sort((a, b) => {
    const ia = order.indexOf(a.id);
    const ib = order.indexOf(b.id);
    return (ia < 0 ? order.length : ia) - (ib < 0 ? order.length : ib);
  });

export const LearnPage = () => {
  const { act, data } = useBackend<Data>();
  const {
    forms = [],
    techniques = [],
    ranks = [],
    spells = [],
    spellStates: rawStates,
    formLevels = [],
    techniqueLevels = [],
    unspentFormPoints = 0,
    unspentTechniquePoints = 0,
    highestSlot = null,
    bonusTechnique = 0,
    bonusTechniqueCap = 0,
    slotLevelsCast = 0,
    nextMilestone = null,
    tradition,
    slotInfo,
    unlearnMode,
    usesPreparation,
  } = data;

  const [formFilter, setFormFilter] = useState<string | null>(null);
  const [techniqueFilter, setTechniqueFilter] = useState<string | null>(null);
  const [selectedPath, setSelectedPath] = useState<string | null>(null);

  const spellStates = toStates(rawStates);
  const catalogue = useCatalogue(spells);
  const ctx: BlockerContext = { ranks, catalogue, spellStates, highestSlot };

  const formRows = orderTracks(formLevels, forms);
  const techniqueRows = orderTracks(techniqueLevels, techniques);
  // A filter on a form that is no longer shown counts as no filter.
  const selectedForm = formRows.some((track) => track.id === formFilter)
    ? formFilter
    : null;

  const shown = spells.filter((spell) => !!spellStates[spell.path]);
  const inForm = selectedForm
    ? shown.filter((spell) => spell.form === selectedForm)
    : shown;
  const selectedTechnique =
    techniqueFilter && techniques.includes(techniqueFilter)
      ? techniqueFilter
      : null;
  // Chips for techniques with spells here, and the chosen one even without.
  const chipTechniques = techniques.filter(
    (technique) =>
      technique === selectedTechnique ||
      inForm.some((spell) => spell.technique === technique),
  );
  const visible = selectedTechnique
    ? inForm.filter((spell) => spell.technique === selectedTechnique)
    : inForm;

  const spell = selectedPath ? catalogue.get(selectedPath) : undefined;
  const state = selectedPath ? spellStates[selectedPath] : undefined;

  return (
    <Stack fill className="SpellBook__learn">
      <Stack.Item className="SpellBook__zone SpellBook__zone--rail">
        <CraftRail
          tradition={tradition}
          slotInfo={slotInfo}
          bonusTechnique={bonusTechnique}
          bonusTechniqueCap={bonusTechniqueCap}
          slotLevelsCast={slotLevelsCast}
          nextMilestone={nextMilestone}
          unspentFormPoints={unspentFormPoints}
          unspentTechniquePoints={unspentTechniquePoints}
          formRows={formRows}
          techniqueRows={techniqueRows}
          selectedForm={selectedForm}
          selectedTechnique={selectedTechnique}
          onSelectForm={setFormFilter}
          onSelectTechnique={setTechniqueFilter}
          onInvestForm={(form) => act('invest_form', { form })}
          onInvestTechnique={(technique) =>
            act('invest_technique', { technique })
          }
        />
      </Stack.Item>
      <Stack.Item grow className="SpellBook__zone">
        <Catalogue
          spells={visible}
          spellStates={spellStates}
          ctx={ctx}
          techniques={chipTechniques}
          selectedForm={selectedForm}
          selectedTechnique={selectedTechnique}
          selectedPath={selectedPath}
          onSelectTechnique={setTechniqueFilter}
          onSelect={setSelectedPath}
        />
      </Stack.Item>
      <Stack.Item className="SpellBook__zone SpellBook__zone--detail">
        <SpellDetail
          spell={spell}
          state={state}
          ctx={ctx}
          formTrack={spell && formLevels.find((t) => t.id === spell.form)}
          techniqueTrack={
            spell?.technique
              ? techniqueLevels.find((t) => t.id === spell.technique)
              : undefined
          }
          unlearnMode={unlearnMode}
          usesPreparation={usesPreparation}
          onLearn={(path) => act('learn_spell', { path })}
          onUnlearn={(path) => act('unlearn_spell', { path })}
          onForget={(path) => act('forget_spell', { path })}
        />
      </Stack.Item>
    </Stack>
  );
};
