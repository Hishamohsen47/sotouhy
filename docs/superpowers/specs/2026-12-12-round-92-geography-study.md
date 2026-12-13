# Round 92 — Geographical route research
Date: 2026-12-12. Status: research and candidate graph for approval, not an implementation specification. This note supersedes the earlier design's geographical assumption of a compulsory Giza finale on every route; it does not yet replace its run-length, save or unlock decisions.

## Principles
- Downtown (0) and Islamic Cairo (1) are central hubs; Islamic Cairo represents historic Cairo near Khan el-Khalili, not the identical administrative area of Old Cairo/Fustat.
- Real geography determines plausible connectivity; discovery, stage and run rules determine available directed exits. The geographic graph is undirected, not a promise of unrestricted backtracking. Highway transfers are not continuous rooftop jumps. Retain existing vehicle/coach transfer scenes for long distances.
- Preserve stable IDs, 14 existing districts, Last Call as a Giza variant, existing mechanics, art and save slots. No new content or gameplay changes in this research step.
- The Giza node denotes the existing pyramids-area district, not all of Giza Governorate. El-Shobak El-Gharbi belongs to the Badrashein area on the west bank. Names of road corridors are inspiration, not verified turn-by-turn itineraries or current road-access advice.

## Candidate core edges (bidirectional geographic relationships)
| IDs | Districts | Real-world corridor / rationale |
| --- | --- | --- |
| 0–1 | Downtown – Islamic Cairo | Attaba / Al-Azhar, central streets |
| 0–2 | Downtown – Zamalek | Qasr El Nil / 15 May bridge connections |
| 0–3 | Downtown – Giza | central Nile crossings, Dokki and Haram approach |
| 0–4 | Downtown – Maadi | Qasr El Ainy / Nile Corniche |
| 1–2 | Islamic Cairo – Zamalek | central streets and Nile crossings |
| 1–3 | Islamic Cairo – Giza | central streets and Nile crossings; not adjacent to pyramids |
| 1–4 | Islamic Cairo – Maadi | Salah Salem / historic southern Cairo / Autostrad corridor |
| 2–3 | Zamalek – Giza | Galaa / 6 October bridge and western city roads |
| 2–10 | Zamalek – 6th October | 15 May Bridge / 26 July Axis |
| 3–10 | Giza – 6th October | westward Wahat / ring-road corridor |
| 3–4 | Giza – Maadi | Ring Road / Moneib bridge |
| 3–6 | Giza – El-Shobak | Mariouteya / Saqqara / Badrashein corridor |
| 4–5 | Maadi – Helwan | Autostrad or Nile Corniche |
| 4–9 | Maadi – Fifth Settlement | Ring Road / Hasaballah El-Kafrawi Axis |
| 5–9 | Helwan – Fifth Settlement | Middle Ring Road |
| 5–6 | Helwan – El-Shobak | Middle Ring Road, Helwan Nile crossing, Badrashein approach |

Central streets and local approaches in this table are schematic judgments; government project descriptions substantiate the major axes and crossing corridors, not every neighborhood-to-neighborhood itinerary.

## Candidate later cross-city shortcuts (not mandatory doors)
| IDs | Districts | Corridor |
| --- | --- | --- |
| 5–10 | Helwan – 6th October | Middle Ring Road |
| 9–10 | Fifth Settlement – 6th October | Middle Ring Road |
| 6–10 | El-Shobak – 6th October | approach through Badrashein / western Middle Ring Road |
| 0–9 | Downtown – Fifth Settlement | 6 October Bridge and Al-Moshir Axis toward New Cairo |

Avoid making all physically connected roads into gameplay exits. These four candidates should be gated later if adopted.

## Existing long-distance transfers (retain)
- 10 -> 11: 6th October -> Alexandria; 26 July corridor joins Cairo–Alexandria Desert Road. Existing van scene.
- 9 -> 12: Fifth Settlement -> South Sinai; Cairo–Suez road, Ahmed Hamdi tunnel and South Sinai roads. Existing coach scene.
- 5 -> 13 and 6 -> 13: Helwan or El-Shobak -> Aswan; Upper Egypt Nile Valley road network, including Cairo–Aswan agricultural roads and western desert corridor. Existing southbound transfer scene.
- Regional nodes remain geographically distant terminal destinations in the current game; no direct Alexandria–Sinai–Aswan route is proposed. Actual regional travel is time-compressed, not continuous across rooftops.

## Fictional rooftop districts
7 Pigeon Loft Roof: proposed local rooftop zone associated with El-Shobak (6), consistent with existing pigeon lofts/gardens and rural base. Edge 6–7.
8 The Scaffold: proposed construction zone associated with Fifth Settlement (9), consistent with modern construction and suspended platforms. Edge 9–8.
Neither location is an actual named district. These are design placements awaiting approval, not factual geographical claims. Do not add map pins at invented precise addresses or change IDs.

## Sources checked
- [Cairo Governorate — Qasr El Nil bridge](https://www.cairo.gov.eg/ar/culture/cairo-history/modern-landmarks/qasr-el-nil-bridge/) — Tahrir/ Gezira connection.
- [Cairo Governorate — Helwan–Maadi–central Cairo bus corridor, 2019](https://cairo.gov.eg/ar/governorate-entities/companies-and-authorities-news/2019/490cd3af43af48608a89dedae31ea3fc) — Nile Corniche, Qasr El Ainy, Tahrir.
- [Masrawy reporting Giza Governorate — 26 July Axis, 2023](https://www.masrawy.com/news/news_egypt/details/2023/5/7/2410005/) — 15 May, west Cairo, Cairo–Alexandria Desert Road and October.
- [Cairo Governorate — Salah Salem / historic Cairo connection](https://www.cairo.gov.eg/ar/news/2026/677d4aa3b0204f99b42e3b55afb78c29) — southern historic districts and Autostrad links; project context, not claim every segment opened.
- [Presidency — Middle Ring Road opening](https://www.presidency.eg/ar/المشاريع-القومية/افتتاح-الطريق-الدائري-الأوسطي/) — Autostrad/Nile crossing and Helwan bridge.
- [Presidency — Middle Ring Road, Dec 18 2020](https://www.presidency.eg/ar/قسم-الأخبار/أخبار-رئاسية/الرئيس-عبد-الفتاح-السيسي-يتفقد-الطريق-الدائري-الأوسطي-أعرض-طريق-بالشرق-الأوسط-18-12-2020/) — New Cairo, Helwan, October, Badrashein, Wahat and intersecting highways.
- [Presidency — Greater Cairo projects, Feb 25 2022](https://www.presidency.eg/ar/قسم-الأخبار/أخبار-رئاسية/الرئيس-عبد-الفتاح-السيسي-يتفقد-عدد-من-مشروعات-تطوير-القاهرة-الكبرى-25-2-2022/) — Hasaballah El-Kafrawi link from Maadi toward New Cairo.
- [Presidency — Ring Road inspection, June 4 2021](https://www.presidency.eg/AR/قسم-الأخبار/أخبار-رئاسية/الرئيس-عبد-الفتاح-السيسي-يقوم-بجولة-تفقدية-لمتابعة-أعمال-التطوير-للطريق-الدائري-4-6-2021/) — Moneib Nile bridge.
- [Al-Ahram — Saqqara and Mariouteya roads](https://gate.ahram.org.eg/News/2696537.aspx) — Badrashein connections.
- [SIS — Rod El Farag / Tahya Misr corridor](https://sis.gov.eg/ar/الرئاسة/شؤون-داخلية/مشروعات-قومية-وافتتاحات/محور-روض-الفرج-وكوبري-تحيا-مصر-الم-لج-م/) — 6 October Bridge to Al-Moshir and New Cairo.
- [Presidency — Cairo–Alexandria Desert Road](https://www.presidency.eg/ar/المشاريع-القومية/طريق-القاهرة-الإسكندرية-الصحراوي/).
- [Presidency — Cairo–Suez road](https://www.presidency.eg/ar/المشاريع-القومية/تطوير-طريق-القاهرة-السويس/).
- [Presidency — Ahmed Hamdi tunnel 2](https://www.presidency.eg/ar/المشاريع-القومية/افتتاح-نفق-الشهيد-أحمد-حمدي2/).
- [SIS — Upper Egypt western desert road development](https://sis.gov.eg/ar/المركز-الإعلامي/الأخبار-والتقارير/وزير-النقل-يتفقد-مواقع-العمل-بمشروع-تطوير-طريق-الصعيد-الصحراوي-الغربي/).

## Decision boundary
Research establishes plausible connectivity only. No finalized unlocked pools, permitted return edges, stage/finale policy, number of deliveries per night, contract treatment or save migration yet. The previously proposed fixed three-stop introduction and Giza finale assumptions must be reconciled with this graph. Retain Round 92 Task 2 code and prior tests; Task 3 remains deferred until the revised design and plan are approved. No new art, road levels, abilities or graphics modes. The core and fictional/transfer edges connect all 14 IDs as a graph; this is not a proof of actual game-route reachability or playability. Next design checkpoint: confirm whether to keep the four candidate shortcuts and the two proposed fictional district placements, then derive actual legal directed exits and ending rules.
