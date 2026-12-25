class_name Moods
## Time of day and weather for each part of a song. Every number blends smoothly from one mood to the next.
## tex/rot: which sky photo and how it is turned   sun, sun_c, sun_e: direction, colour, strength   amb: light from the sky
## fog, fog_d: colour and thickness of the air   haze: air in front of the mountains   rays: light shafts   night: 0..1 stars and aurora
## weather: snow 0..1 falling snow   wind 0..1   mist 0..1 banks of low mist   dust 0..1 glittering ice crystals   cover 0..1 storm cloud   bolt 0..1 lightning
## sky: blue 0..1 the gradient before sunrise   aurora, stars 0..1   burn 0..1 how hard a low sun burns through
const SKY := {
	# calm, before the sun. mist in the trees
	"bluehour": {"rays": 0.0, "tex": "dusk", "rot": 0.205, "gain": 0.55, "night": 0.35, "sun": Vector3(0.55, 0.22, -0.8), "sun_c": Color(0.62, 0.72, 1.0), "sun_e": 0.55, "amb": Color(0.34, 0.46, 0.8), "amb_e": 0.72, "fog": Color(0.4, 0.5, 0.7), "fog_d": 0.0044, "haze": 0.42, "expo": 1.05, "glow": 0.06, "snow": 0.1, "wind": 0.1, "mist": 0.8, "dust": 0.0, "cover": 0.0, "bolt": 0.0, "blue": 1.00, "aurora": 0.00, "stars": 0.45, "burn": 0.00},
	# first sun, ice crystals glittering in the air
	"dawn": {"rays": 0.6, "tex": "dawn", "rot": -0.010, "gain": 1.0, "night": 0.0, "sun": Vector3(0.62, 0.36, -0.7), "sun_c": Color(1.0, 0.8, 0.58), "sun_e": 1.42, "amb": Color(0.5, 0.64, 0.9), "amb_e": 0.62, "fog": Color(0.8, 0.8, 0.86), "fog_d": 0.0022, "haze": 0.20, "expo": 1.0, "glow": 0.0, "snow": 0.06, "wind": 0.15, "mist": 0.35, "dust": 1.0, "cover": 0.0, "bolt": 0.0, "blue": 0.00, "aurora": 0.00, "stars": 0.00, "burn": 0.35},
	# the light goes flat, wind picks up
	"gather": {"rays": 0.2, "tex": "dawn", "rot": -0.051, "gain": 0.8, "night": 0.0, "sun": Vector3(0.62, 0.4, -0.7), "sun_c": Color(0.92, 0.84, 0.78), "sun_e": 0.8, "amb": Color(0.55, 0.62, 0.76), "amb_e": 0.7, "fog": Color(0.62, 0.66, 0.74), "fog_d": 0.0046, "haze": 0.45, "expo": 0.98, "glow": 0.0, "snow": 0.55, "wind": 0.6, "mist": 0.5, "dust": 0.0, "cover": 0.75, "bolt": 0.0, "blue": 0.00, "aurora": 0.00, "stars": 0.00, "burn": 0.10},
	# blizzard
	"storm": {"rays": 0.0, "tex": "dawn", "rot": -0.051, "gain": 0.6, "night": 0.0, "sun": Vector3(0.5, 0.6, -0.6), "sun_c": Color(0.7, 0.8, 1.0), "sun_e": 0.55, "amb": Color(0.4, 0.5, 0.7), "amb_e": 0.78, "fog": Color(0.36, 0.43, 0.55), "fog_d": 0.0108, "haze": 0.65, "expo": 1.0, "glow": 0.04, "snow": 1.0, "wind": 1.0, "mist": 0.7, "dust": 0.0, "cover": 1.0, "bolt": 1.0, "blue": 0.00, "aurora": 0.00, "stars": 0.00, "burn": 0.00},
	# the storm has blown through. hard, clean light
	"day": {"rays": 0.35, "tex": "day", "rot": -0.05, "gain": 1.05, "night": 0.0, "sun": Vector3(0.6, 0.62, -0.45), "sun_c": Color(1.0, 0.96, 0.88), "sun_e": 1.45, "amb": Color(0.5, 0.68, 0.98), "amb_e": 0.62, "fog": Color(0.7, 0.82, 0.96), "fog_d": 0.0016, "haze": 0.23, "expo": 1.0, "glow": 0.0, "snow": 0.05, "wind": 0.35, "mist": 0.0, "dust": 0.5, "cover": 0.0, "bolt": 0.0, "blue": 0.00, "aurora": 0.00, "stars": 0.00, "burn": 0.12},
	# inside the glacier
	"cave": {"rays": 0.0, "tex": "day", "rot": -0.05, "gain": 0.9, "night": 0.0, "sun": Vector3(0.6, 0.62, -0.45), "sun_c": Color(0.5, 0.8, 1.0), "sun_e": 0.1, "amb": Color(0.35, 0.54, 0.72), "amb_e": 0.40, "fog": Color(0.035, 0.13, 0.21), "fog_d": 0.0045, "haze": 0.3, "expo": 1.15, "glow": 0.1, "snow": 0.0, "wind": 0.0, "mist": 0.4, "dust": 0.3, "cover": 0.0, "bolt": 0.0, "blue": 0.00, "aurora": 0.00, "stars": 0.00, "burn": 0.00},
	# last light above a sea of cloud
	"dusk": {"rays": 0.7, "tex": "dusk", "rot": 0.205, "gain": 1.0, "night": 0.0, "sun": Vector3(-0.6, 0.26, -0.75), "sun_c": Color(1.0, 0.52, 0.42), "sun_e": 1.35, "amb": Color(0.52, 0.48, 0.86), "amb_e": 0.6, "fog": Color(0.72, 0.56, 0.72), "fog_d": 0.0024, "haze": 0.3, "expo": 1.0, "glow": 0.0, "snow": 0.05, "wind": 0.25, "mist": 0.2, "dust": 0.4, "cover": 0.0, "bolt": 0.0, "blue": 0.00, "aurora": 0.00, "stars": 0.00, "burn": 0.50},
	# aurora, still air
	"night": {"rays": 0.0, "tex": "dusk", "rot": 0.205, "gain": 0.2, "night": 1.0, "sun": Vector3(0.52, 0.5, -0.72), "sun_c": Color(0.56, 0.72, 1.0), "sun_e": 0.62, "amb": Color(0.2, 0.33, 0.62), "amb_e": 0.8, "fog": Color(0.055, 0.115, 0.24), "fog_d": 0.003, "haze": 0.3, "expo": 1.15, "glow": 0.22, "snow": 0.12, "wind": 0.2, "mist": 0.2, "dust": 0.2, "cover": 0.0, "bolt": 0.0, "blue": 0.00, "aurora": 1.00, "stars": 1.00, "burn": 0.00},
	# thunder over the glacier
	"nightstorm": {"rays": 0.0, "tex": "dusk", "rot": 0.205, "gain": 0.2, "night": 1.0, "sun": Vector3(0.52, 0.5, -0.72), "sun_c": Color(0.56, 0.68, 1.0), "sun_e": 0.45, "amb": Color(0.22, 0.3, 0.52), "amb_e": 0.85, "fog": Color(0.075, 0.11, 0.19), "fog_d": 0.007, "haze": 0.55, "expo": 1.18, "glow": 0.18, "snow": 0.9, "wind": 1.0, "mist": 0.5, "dust": 0.0, "cover": 0.9, "bolt": 1.0, "blue": 0.00, "aurora": 0.50, "stars": 0.60, "burn": 0.00},
	# a red dawn under the storm wall. the hardest part of the song
	"crimson": {"rays": 0.8, "tex": "dusk", "rot": 0.081, "gain": 0.6, "night": 0.0, "sun": Vector3(0.1, 0.16, -0.98), "sun_c": Color(1.0, 0.26, 0.14), "sun_e": 1.35, "amb": Color(0.4, 0.24, 0.42), "amb_e": 0.74, "fog": Color(0.46, 0.16, 0.16), "fog_d": 0.0042, "haze": 0.42, "expo": 1.05, "glow": 0.0, "snow": 0.45, "wind": 0.8, "mist": 0.3, "dust": 0.0, "cover": 0.62, "bolt": 0.35, "blue": 0.00, "aurora": 0.00, "stars": 0.00, "burn": 1.00},
	# over. warm, clear, quiet
	"sunrise": {"rays": 0.75, "tex": "dawn", "rot": 0.082, "gain": 1.05, "night": 0.0, "sun": Vector3(0.14, 0.3, -0.95), "sun_c": Color(1.0, 0.74, 0.48), "sun_e": 1.5, "amb": Color(0.54, 0.62, 0.92), "amb_e": 0.66, "fog": Color(0.92, 0.8, 0.76), "fog_d": 0.0022, "haze": 0.33, "expo": 1.0, "glow": 0.0, "snow": 0.05, "wind": 0.1, "mist": 0.4, "dust": 1.0, "cover": 0.0, "bolt": 0.0, "blue": 0.00, "aurora": 0.00, "stars": 0.00, "burn": 0.60},
}
