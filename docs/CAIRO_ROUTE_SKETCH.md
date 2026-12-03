# Sotouhy campaign map

The campaign starts in Downtown and takes three deliveries. On the first night and in Daily City, Downtown's two doors use the original Cairo pool. On later regular nights, one door still uses that pool and the other points to a gateway district.

Find the signed door in its room and press Down to commit. On later nights the gateways can offer a third door for an intercity departure. The trip happens between districts and the destination has its own delivery and ending.

```mermaid
flowchart LR
    Start["Downtown · وسط البلد"] --> Fork{"Two seeded doors"}
    Fork -->|"Original pool"| Local["Islamic Cairo · Zamalek · Maadi<br/>Helwan · El-Shobak El-Gharbi<br/>سطح الغية · السقالة"]
    Fork -->|"Later-night gateway"| Gateway["التجمع الخامس · ٦ أكتوبر<br/>Helwan · El-Shobak El-Gharbi"]
    Local --> Choices{"Signed exit rooms"}
    Gateway --> Choices
    Choices --> Giza["Giza · الجيزة"]
    Choices -->|"Later nights"| Signal["اخر ندا · Broadcast tower"]
    Signal --> Relays["Tune three relays, then clear the antenna deck"] --> Broadcast["Broadcast ending"]
    Giza --> GizaEnding["Giza ending"]
    Gateway -->|"التجمع الخامس · eastbound coach"| Sinai["South Sinai · سيناء"]
    Gateway -->|"٦ أكتوبر · northwest courier van"| Alex["Alexandria · الإسكندرية"]
    Local -. "السقالة · later nights" .-> Antel["العنتيل · underground trial"]
    Gateway -->|"حلوان or الشوبك الغربي · Nile Valley transfer"| Aswan["Aswan · أسوان"]
    Local -->|"حلوان or الشوبك الغربي · later nights"| Aswan
    Sinai --> SinaiEnding["Weather log for the ridge guide"]
    Alex --> AlexEnding["Glass lens for the harbour keeper"]
    Aswan --> AswanEnding["Repaired radio for the ferry keeper"]
```

## وردية آخر الليل

In regular runs, Downtown's first door starts **Rooftop Express** and the second starts **Supply Delivery**. Their destinations still follow the seeded district pool. An on-time express handoff pays 25 coins before the second kiosk and pre-tunes the first relay if the run reaches Last Call. The supply route marks a pickup that refills one flask. Collect it and finish the delivery to arrive at any finale with up to 35 life restored and one flask refilled. Late or skipped jobs still lead to the same available endings. The final doors in Alexandria, South Sinai, Aswan and Last Call now require defeating their own guardians. Giza still ends with Al-Mansi or En-Nadaha on alternate nights.

Three seeded middle-district variants use early shortcuts, late shortcuts, or a basement detour where the district has room. The supply pickup favors the cache route. Two-floor maps use the lower route instead of adding a basement.

```mermaid
flowchart LR
    D["Downtown"] --> E["Rooftop Express"]
    D --> S["Supply Delivery"]
    E --> M["Seeded Cairo middle district"]
    S --> M
    M --> K["Am Sayed’s kiosk · contract result"]
    K --> G["Giza"]
    K --> L["اخر ندا · later-night tower"]
    K --> O["6 October → Alexandria"]
    K --> F["Fifth Settlement → South Sinai"]
    K --> H["Helwan / El-Shobak → Aswan"]
```

## Islamic Cairo maze prototype

Regular new runs generate an early lantern crossroads, a rooftop route and a lower route. The two meet at a kiosk junction. Seeds move the shortcut and cache, and some lower routes dip into the basement. The map shows the rooftop links in blue, the alley links in amber and the shortcut as a dashed line. A deliberate roof gap drops into the alley beside a reversible shaft.

The pilot uses Sotouhy’s current room templates and campaign exits. Old saves and Daily City use their original layout. Use the lantern-maze playtest in the handoff to compare seeds 3, 7 and 42.

## District landmarks and detours

Regular nights add optional marked stops to the older mazes. Later Downtown maps can open a shortcut near the start. The Cairo stops include the lantern alley, Nile pulleys, a villa garden, steam roofs, and canal-side pigeon lofts. Giza offers a breather before the final encounter. In the regional finales, Alexandria adds a breakwater crossing, Sinai rewards both elevations, and Aswan adds a lower temple approach.

## In-game route journal

Open **Route journal** from the title screen to see both maps. Viewed finale doors become discoveries and finished deliveries store their ending cards. On the receipt after a regular win, **Choose a route for next night** can guarantee a completed region's Cairo gateway. The other Downtown door remains available.

## Geographic map

### Egypt overview

```text
                             NORTH ↑
                                Mediterranean Sea
       Alexandria ●                                      North Sinai
                  \ northwest                        ║
                   \              Nile Delta        ║ Suez Canal
                    \                 │             ║
                     Greater Cairo ● ─────────→ Suez crossing
                                      │                  \     Gulf of Aqaba
                                      │           Gulf of \
                                      │             Suez   ● South Sinai highlands
                                      │
                                  Nile Valley
                                      │
                                      ● Aswan · Elephantine and the Nile islands
                             SOUTH ↓
```

The eastbound trip crosses the Suez corridor before reaching the South Sinai highlands. Alexandria sits on the Mediterranean northwest of Cairo. Aswan lies far upstream along the Nile, south of Greater Cairo. The intercity links compress travel time to the kiosk transition.

### Greater Cairo inset

```text
             WEST OF THE NILE        NILE                EAST OF THE NILE

                                     Zamalek             Downtown · Islamic Cairo
   6th of October City ── Giza       island
                   اخر ندا (fictional)                  Fifth Settlement · New Cairo
                                     │                   Maadi
                                     │                   Helwan
   El-Shobak El-Gharbi · Badrashin   │
                                     ↓ Nile Valley
```

The inset preserves approximate directions. Central Cairo spans several dense routes. Helwan condenses an industrial city into a compact map and El-Shobak condenses a village into a shallow route with canals, fields, and pigeon lofts. سطح الغية and السقالة are fictional Cairo rooftop sites, and اخر ندا is a fictional west-bank tower.

## Place research and game adaptation

| Place | Geography and setting | In Sotouhy |
| --- | --- | --- |
| التجمع الخامس | Fifth Settlement is part of New Cairo on the eastern side of the metro area. South Teseen is a real corridor. [Cairo Governorate](https://www.cairo.gov.eg/ar/news/2026/may/4253955bffa3430db442f6aafa7f3054) | Glass-fronted blocks, maintenance cradles, and the coach departure toward Sinai. |
| ٦ أكتوبر | A planned city west of the Nile in Greater Cairo. The route represents 6th of October City itself. [EBRD Green Cities](https://www.ebrdgreencities.com/our-cities/cities/6th-of-october-city) | Workshop roofs, cargo platforms, steam vents, and a northwest courier van to Alexandria. |
| الإسكندرية | Mediterranean port city. The Eastern Harbour extends westward toward Qaitbay. [Egyptian Ministry of Tourism and Antiquities](https://egymonuments.gov.eg/en/sunken-monuments/eastern-harbor/) | Swell-driven rafts cross the harbour. The courier fits a new lens at the middle pier, relights the lantern, and continues to the keeper. |
| سيناء | A peninsula east of the Suez corridor. The playable route focuses on the mountains and wadis of the South Sinai interior around Saint Catherine. [State Information Service](https://sis.gov.eg/en/egypt/tourism/environmental-tourism/saint-catherine-nature-reserve/) · [Egypt geography](https://sis.gov.eg/en/egypt/basic-information/) | An exposed granite ridge with a climbing supply rig and a lower wadi route meet at an oasis. The guide waits beyond the oasis for the weather log. |
| أسوان | Upper Egyptian Nile city with the island of Elephantine, granite quarries and a long connection to Nubia. [Egyptian Ministry of Tourism and Antiquities](https://egymonuments.gov.eg/archaeological-sites/aswan/) | A felucca crosses the Nile to a fictional Pharaonic landing. Climb the stone terraces and find the carved boat marker on the way to the ferry keeper. |

[Greater Cairo regional map](https://www.egyptarch.gov.eg/sites/default/files/pdf/Books/Cairo%20Contested_2517_0.pdf#page=15) · [Cairo Governorate South Area](https://www.cairo.gov.eg/en/governorate-entities/areas/south-area/) · [Egyptian gazette listing El-Shobak El-Gharbi](https://mediadr.sis.gov.eg/bitstream/handle/123456789/17956/WQ269_20221203_0226.pdf?isAllowed=y&sequence=1#page=21)
