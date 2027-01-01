# Launch research and industrial costs

[Player guide](PLAYER_GUIDE.en.md) · [简体中文](BALANCE.md)

## 0.2.0 · From first plates to first launch

Reserve **27 iron plates, two copper plates and two shafts** for the research center and the first five mechanical cards. Use the shafts in your starting kit. Put the firebox next to the furnace to start with less stored heat. Add branches when the workshop expands.

### Cold start and steady output

Measurements use Factorio 2.1.28, normal quality, no modules and no forced draft. The benchmark feeds iron ore directly to each furnace at 15 °C. Megastructures uses one starter firebox, two industrial heat pipes and one basic heat smelter. Coal figures use burner energy debits including warm-up. Mining and transport are outside this test.

| Measurement | Vanilla stone furnace | Megastructures 0.2.0 |
| --- | ---: | ---: |
| First plate, seconds | 3.2 | 6.3 |
| Tenth plate, seconds | 32.0 | 20.7 |
| Hundredth plate, seconds | 320.0 | 164.7 |
| Coal for 100 plates | 7.20 | 4.24 |
| Coal for 1,000 plates | 72.00 | 36.64 |
| Plates within a minute on a single coal | 13 | 13 |

The stone furnace delivers the first plate sooner. The short heat branch pulls ahead by ten plates. Rated output is 37.5 iron plates per minute on a basic furnace and 56.25 on an industrial alloy smelter. A 90 RPM wind-driven drill can mine 45 ordinary iron ore per minute. Five such drills can supply six basic furnaces. Alternatively, share the shaft and let a blocked drill release torque for other machines.

### Research demand

The launch route has 22 nodes. Five are practice events and 17 consume cards. Optical, control and quality research are optional. These totals cover only science made with standard recipes. The site, rocket and general construction have separate budgets.

| Scope | Mechanical M | Material A | Thermal T | Fluid F | Chemical H | Electrical E | Total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Structures, propulsion and launch complex | 2,400 | 1,650 | 1,600 | 1,600 | 2,400 | 850 | 10,500 |
| Of which launch complex alone | 850 | 850 | 850 | 850 | 850 | 850 | 5,100 |
| All required ground research | 4,363 | 4,500 | 2,790 | 3,300 | 4,400 | 2,600 | **21,953** |

The last three projects account for 47.83% of all cards. Ground research takes **234,170 standard lab-seconds** or 65.05 lab-hours. Tracing the vanilla 2.1.28 rocket silo gives 17,695 packs and 62.34 lab-hours. Parallel labs, shaft speeds, material supply and construction affect actual time.

Fractional batches consume 55,802.5 iron ore, 30,880 copper ore, 35,400 stone and 1,395 coal. Steam production consumes water. Fuel is separate. The two oil cases below supply gas for the cards only and reserve no light oil or lubricant for the rocket.

| Oil processing | Crude oil | Water |
| --- | ---: | ---: |
| Basic oil | 342,222.22 | 231,000.00 |
| Advanced oil with both cuts cracked to gas | 157,948.72 | 440,282.05 |

### A workshop budget

The [calculator](../tools/balance/README.md) separately prices an explicit set of machine purchases, research, the four launch buildings and one vehicle with payload. It rounds up batches, carries surplus forward and switches production routes only after unlock. The standard plan uses 64,529 iron ore. A lathe for gears, balls, precision frames and mechanical cards reduces this to 57,875 including the lathe, saving **6,654 ore**. Layout determines whether torque and steel supply can keep up.

Distances, defenses, total logistics, construction delays and power plant fuel remain outside the model. Separate scenarios verify manufacturing, research, automatic launches and recovery. No full human playthrough has been timed. See [progression checks](dev/PROGRESSION.md) and the [economy tools](../tools/balance/README.md).
