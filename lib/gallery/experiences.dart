import 'package:flutter/material.dart';

import '../core/experience_shell.dart';
import '../experiences/coin_jar/coin_jar_page.dart';
import '../experiences/globe/globe_page.dart';
import '../experiences/island_timer/island_timer_page.dart';
import '../experiences/light_switch/light_switch_page.dart';
import '../experiences/polaroid/polaroid_page.dart';
import '../experiences/receipt/receipt_page.dart';
import '../experiences/safe_dial/safe_dial_page.dart';
import '../experiences/sticker/sticker_page.dart';
import '../experiences/ticket/ticket_page.dart';
import '../experiences/voice_orb/voice_orb_page.dart';

ExperienceInfo _at(int i) => experiences[i];

/// The ten MOTION experiences, in gallery order.
final List<ExperienceInfo> experiences = [
  ExperienceInfo(
    number: 1,
    id: 'light-switch',
    title: 'Light Switch',
    product: 'Folio · Reading',
    technique: 'Spring physics',
    summary: 'Pull the ball-chain cord to switch the reader between day and night.',
    background: const Color(0xFFF4EFE6),
    foreground: const Color(0xFF1C1A17),
    accent: const Color(0xFFB4502B),
    builder: (_) => LightSwitchPage(info: _at(0)),
  ),
  ExperienceInfo(
    number: 2,
    id: 'receipt-print',
    title: 'Receipt Print',
    product: 'Hearth · Coffee',
    technique: 'Stepped feed',
    summary: 'Pay and a thermal receipt feeds, curls, tears and settles.',
    background: const Color(0xFF17120E),
    foreground: const Color(0xFFF3E9DA),
    accent: const Color(0xFFE0A15E),
    builder: (_) => ReceiptPage(info: _at(1)),
  ),
  ExperienceInfo(
    number: 3,
    id: 'coin-jar',
    title: 'Coin Jar',
    product: 'Stash · Savings',
    technique: 'Rigid bodies',
    summary: 'Every deposit drops a simulated coin into a glass jar.',
    background: const Color(0xFFE9EFE6),
    foreground: const Color(0xFF14231B),
    accent: const Color(0xFFE2A93B),
    builder: (_) => CoinJarPage(info: _at(2)),
  ),
  ExperienceInfo(
    number: 4,
    id: 'polaroid',
    title: 'Polaroid',
    product: 'Grain · Instant',
    technique: 'Colour matrix',
    summary: 'Fire the shutter, then watch the print eject and develop.',
    background: const Color(0xFF0D0D0D),
    foreground: const Color(0xFFF4F1EA),
    accent: const Color(0xFFF2B33D),
    builder: (_) => PolaroidPage(info: _at(3)),
  ),
  ExperienceInfo(
    number: 5,
    id: 'ticket-tear',
    title: 'Ticket Tear',
    product: 'Admit · Events',
    technique: 'Seeded tear',
    summary: 'Tear the stub along the perforation to get in.',
    background: const Color(0xFF0B1024),
    foreground: const Color(0xFFEFF1FA),
    accent: const Color(0xFF7FD3FF),
    builder: (_) => TicketPage(info: _at(4)),
  ),
  ExperienceInfo(
    number: 6,
    id: 'sticker-peel',
    title: 'Sticker Peel',
    product: 'Stride · Running',
    technique: 'Mesh curl',
    summary: 'Peel the 5K achievement sticker off the run map.',
    background: const Color(0xFFF5F4EF),
    foreground: const Color(0xFF161616),
    accent: const Color(0xFFFF5A2C),
    builder: (_) => StickerPage(info: _at(5)),
  ),
  ExperienceInfo(
    number: 7,
    id: 'voice-orb',
    title: 'Voice Orb',
    product: 'Murmur · Assistant',
    technique: 'GLSL shader',
    summary: 'A shader-rendered fluid orb that listens, thinks and speaks.',
    background: const Color(0xFF07060D),
    foreground: const Color(0xFFEDEBFF),
    accent: const Color(0xFF8C6BFF),
    builder: (_) => VoiceOrbPage(info: _at(6)),
  ),
  ExperienceInfo(
    number: 8,
    id: 'safe-dial',
    title: 'Safe Dial',
    product: 'Keystone · Vault',
    technique: 'Detents',
    summary: 'Spin the combination dial and swing the vault door open.',
    background: const Color(0xFF121417),
    foreground: const Color(0xFFE9ECEF),
    accent: const Color(0xFFE5533D),
    builder: (_) => SafeDialPage(info: _at(7)),
  ),
  ExperienceInfo(
    number: 9,
    id: 'island-timer',
    title: 'Island Timer',
    product: 'Umami Street · Orders',
    technique: 'Live Activity',
    summary: 'A live order countdown with a real iOS Live Activity.',
    background: const Color(0xFF15100C),
    foreground: const Color(0xFFF6EDE2),
    accent: const Color(0xFFFF8A3D),
    builder: (_) => IslandTimerPage(info: _at(8)),
  ),
  ExperienceInfo(
    number: 10,
    id: 'map-to-globe',
    title: 'Map to Globe',
    product: 'Meridian · Travel',
    technique: 'Projection',
    summary: 'Pinch out and the flat map rolls up into a globe.',
    background: const Color(0xFF060D1F),
    foreground: const Color(0xFFE8EEFF),
    accent: const Color(0xFF6FA8FF),
    builder: (_) => GlobePage(info: _at(9)),
  ),
];
