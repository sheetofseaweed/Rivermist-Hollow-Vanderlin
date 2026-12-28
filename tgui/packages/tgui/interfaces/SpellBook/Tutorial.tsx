import { Box, Button, Modal } from 'tgui-core/components';

type Step = { title: string; text: string[]; preparersOnly?: boolean };

const buildSteps = (techniqueCap: number): Step[] => [
  {
    title: 'Forms, techniques and ranks',
    text: [
      'Every spell belongs to a form, such as Fire, and most to a technique, such as Destruction.',
      'Points I place in a form raise its rank: Novice, then Adept, Expert and Master. Stronger spells need a higher rank.',
    ],
  },
  {
    title: 'What my known spells hold',
    text: [
      'Every spell I know holds one point of its form and, when it has a technique, one of that too.',
      'In the rows on the left, a filled pip is a point a known spell holds, and a glowing pip is a free point. A new spell needs a free point in both.',
      'Once per long rest I can forget one spell I studied. The points it held come free again in the same form and technique.',
    ],
  },
  {
    title: 'Learning in one click',
    text: [
      'Unspent points can go into any form or technique with the small plus beside it.',
      'I need not place them first: Learn places the unspent points a spell needs and learns it in one step. The panel on the right says exactly what it will use.',
    ],
  },
  {
    title: 'Earning more points',
    text: [
      'Casting skill: every rank brings a form point; Apprentice, Expert and Legendary bring a technique point too.',
      'Casting milestones: the slots I spend on spells bring a form point and a technique point, three times in all.',
      "My god's tasks, or a druid's care for the land: every third one that counts brings a technique point, twice at most. One counts every ten minutes.",
      'A paid lesson from a master of my tradition brings a technique point, twice at most.',
      'Arcane Insight scrolls and study tomes bring form points, and may hold a technique point.',
      `Everything but ranks brings me at most ${techniqueCap} technique points in all.`,
    ],
  },
  {
    title: 'Why a spell is greyed out',
    text: [
      'A grey spell is one I cannot learn yet; its tooltip and the To learn list say why.',
      'It may lie outside my traditions, need a slot of a level I do not hold, or need another spell first. Spells outside my traditions come only from a teacher or a copied scroll, for twice the points.',
    ],
  },
  {
    title: 'Preparing spells',
    preparersOnly: true,
    text: [
      'Some spells must be prepared before I can cast them. The Prepared page lists them, and how many I may hold ready.',
      'I prepare them out of combat, with my grimoire at hand.',
    ],
  },
  {
    title: 'Slots and rest',
    text: [
      'Casting a spell with a level spends one of my slots.',
      'Slots come back when I rest. The summary on the left shows my slots, my short rests and when my next long rest comes, in sleep.',
    ],
  },
];

export const Tutorial = (props: {
  step: number;
  usesPreparation: boolean;
  techniqueCap: number;
  onStep: (step: number | null) => void;
}) => {
  const { usesPreparation, techniqueCap, onStep } = props;
  const steps = buildSteps(techniqueCap).filter(
    (s) => usesPreparation || !s.preparersOnly,
  );
  const index = Math.min(props.step, steps.length - 1);
  const current = steps[index];
  const last = index === steps.length - 1;
  return (
    <Modal className="SpellBook__tutorial" onEscape={() => onStep(null)}>
      <Box className="SpellBook__tutorialCount">
        {index + 1} of {steps.length}
      </Box>
      <Box className="SpellBook__tutorialTitle">{current.title}</Box>
      <Box className="SpellBook__tutorialText">
        {current.text.map((line) => (
          <p key={line}>{line}</p>
        ))}
      </Box>
      <Box className="SpellBook__tutorialButtons">
        <Button
          icon="arrow-left"
          disabled={index === 0}
          onClick={() => onStep(index - 1)}
        >
          Back
        </Button>
        <Button
          icon={last ? 'check' : 'arrow-right'}
          iconPosition="right"
          onClick={() => onStep(last ? null : index + 1)}
        >
          {last ? 'Done' : 'Next'}
        </Button>
        <Button icon="xmark" onClick={() => onStep(null)}>
          Close
        </Button>
      </Box>
    </Modal>
  );
};
