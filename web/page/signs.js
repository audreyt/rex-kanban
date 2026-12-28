// SPDX-License-Identifier: CC0-1.0
const SIGNS = [...'🐶🦊🐼🐨🦁🐸🐵🐧🦉🦇🐺🦄🐝🦋🐌🐞🐢🦎🐙🦑🦀🐡🐬🐳🦈🐊🦓🐘🦛🦏🐫🦒🦘🦙🐐🦌🦃🦚🦜🦢🦩🐇🦝🦡🦫🦦🦥🦔🌵🌲🌴🌱🍀🎍🍄🌾🌷🌹🌺🌸🌻🍎🍐🍊🍋🍌🍉🍇🍓🫐🍈🍒🍑🥭🍍🥥🥝🍅🍆🥑🥦🥒🌽🥕🧄🧅🍠🥐🥯🍞🥖🥨🧀🥚🥞🧇🍔🍟🍕🌭🥪🌮🥗🍝🍜🍣🍱🥟🍤🍙🍡🥮🍢🍧🍦🥧🧁🍰🍮🍭🍬🍫🍿🍩🍪🌰🥜🍯🧃🧋🍵🧊🏀🏈🎾🏐🎱🏓🏸🥊🛹🛷🥌🎣🤿🎽🪁🎨🎬🎤🎧🎹🥁🎷🎺🎸🪕🎻🎲🎯🎳🎮🧩🚗🚌🚜🚲🛵🚂🚁🚀🛸🚢🎡🎢🎠🏰🗼🗽🌋🌈🌙🔭🔬💡🔦🧭📷📺📻💎🔧🔨🧲🧪🧬🧵🧶🔑🎁🎈🪄🎩👑👒🎒👟🧦🧣🧤👓🌂📚📐📎📮🏮🪔🧸🪆🪑🛁🧹🧺🪣🧽'];
const STEP = 89;

export function signOf(nth) {
  const round = Math.floor(nth / SIGNS.length);
  return SIGNS[(nth * STEP) % SIGNS.length] + (round ? SIGNS[round - 1] : '');
}
