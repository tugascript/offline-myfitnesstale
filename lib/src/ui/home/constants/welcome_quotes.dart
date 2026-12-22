// Copyright (C) 2026 Afonso Barracha
//
// This file is part of My Fitness Tale.
//
// My Fitness Tale is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// My Fitness Tale is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with My Fitness Tale.  If not, see <https://www.gnu.org/licenses/>.

import 'dart:math';

const List<String> kWelcomeQuotes = [
  "Let's continue your fitness tale!",
  'Small steps repeated daily build lasting strength.',
  'Consistency beats intensity every single time.',
  'Show up today. Your future self will thank you.',
  'Progress is built one honest rep at a time.',
  'Strong habits turn goals into your normal routine.',
  'You do not have to be perfect to keep moving forward.',
  'Focus on the next set, the next meal, the next day.',
  'Discipline carries you when motivation fades.',
  'Every workout is a vote for the person you want to become.',
  'Rest well, fuel well, train with purpose.',
  'Momentum starts the moment you begin.',
  'Track the work, trust the process, celebrate the trend.',
  'A steady pace covers more ground than a rushed sprint.',
  'Build strength you can carry into everyday life.',
  'Good form today means more strength tomorrow.',
  'Fuel your body like someone you care about.',
  'Slow progress is still real progress.',
  'Let the numbers guide you, not define you.',
  'Today is another chapter worth writing.',
  'The hardest rep is walking through the door.',
  'Earn your recovery by moving with intention.',
  'Your pace, your plan, your progress.',
  'Stack good days and let time do the heavy lifting.',
  'Energy follows action—start small and build up.',
  'Celebrate showing up on the days it felt hard.',
  'Make the healthy choice the easy choice today.',
  'Patient effort beats frantic shortcuts.',
  'Strength is quiet, steady, and earned daily.',
  'Keep it simple: lift, move, eat well, sleep.',
  'One logged session keeps the story moving.',
  'Better than last week is always a win.',
  'Respect the warm-up and honor the cooldown.',
  'Every drop of water and every gram of protein counts.',
  'Turn effort into routine and routine into results.',
  'Trust the trendline, not a single day on the scale.',
  'Stay curious about what your body can do.',
  'Finish what you started—one careful step at a time.',
];

String pickWelcomeQuote([Random? random]) {
  final generator = random ?? Random();
  return kWelcomeQuotes[generator.nextInt(kWelcomeQuotes.length)];
}
