import { useState } from 'react';
import { Box, Button, Tabs } from 'tgui-core/components';

import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { LearnPage } from './LearnPage';
import { PreparedPage } from './PreparedPage';
import { Tutorial } from './Tutorial';
import type { Data } from './types';

type Page = 'learn' | 'prepared';

const Shell = () => {
  const { data } = useBackend<Data>();
  const usesPreparation = !!data.usesPreparation;
  const [page, setPage] = useState<Page>('learn');
  // Null while the tutorial is closed.
  const [tutorialStep, setTutorialStep] = useState<number | null>(null);
  // Falls back to Learn when preparation is switched off while its tab is open.
  const current = page === 'prepared' && !usesPreparation ? 'learn' : page;

  return (
    <Box className="SpellBook">
      <Box className="SpellBook__header">
        <Tabs className="SpellBook__tabs">
          <Tabs.Tab
            icon="book-open"
            selected={current === 'learn'}
            onClick={() => setPage('learn')}
          >
            Learn
          </Tabs.Tab>
          {usesPreparation && (
            <Tabs.Tab
              icon="scroll"
              selected={current === 'prepared'}
              onClick={() => setPage('prepared')}
            >
              Prepared
            </Tabs.Tab>
          )}
        </Tabs>
        <Button
          className="SpellBook__help"
          icon="question"
          tooltip="How spellcraft works"
          tooltipPosition="bottom-end"
          onClick={() => setTutorialStep(0)}
        />
      </Box>
      <Box className="SpellBook__page">
        {current === 'learn' ? <LearnPage /> : <PreparedPage />}
      </Box>
      {tutorialStep !== null && (
        <Tutorial
          step={tutorialStep}
          usesPreparation={usesPreparation}
          techniqueCap={data.bonusTechniqueCap}
          onStep={setTutorialStep}
        />
      )}
    </Box>
  );
};

export const SpellBook = () => (
  <Window width={1100} height={760} title="Spellcraft">
    <Window.Content scrollable={false}>
      <Shell />
    </Window.Content>
  </Window>
);
