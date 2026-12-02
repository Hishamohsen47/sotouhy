# Sotouhy campaign map

The seed picks two of seven middle districts to display as doors in Downtown. A courier chooses by finding and using a door in the level. Later, a middle district can offer two signed doors in different rooms. Both lead to Giza, and the door chosen determines whether the broadcast epilogue plays.

```mermaid
flowchart LR
    Start["Downtown · وسط البلد"] --> Fork{"Two seeded doors"}
    Fork --> Islamic["Islamic Cairo · القاهرة الإسلامية"]
    Fork --> Zamalek["Zamalek · الزمالك"]
    Fork --> Maadi["Maadi · المعادي"]
    Fork --> Helwan["Helwan · حلوان"]
    Fork --> Shobak["El-Shobak El-Gharbi · الشوبك الغربي"]
    Fork --> Garden["سطح الغية"]
    Fork --> Scaffold["السقالة"]
    Scaffold -. "Later nights" .-> Antel["العنتيل · optional underground trial"]
    Islamic --> Finish
    Zamalek --> Finish
    Maadi --> Finish
    Helwan --> Finish
    Shobak --> Finish
    Garden --> Finish
    Scaffold --> Finish
    Finish{"Middle-district exit"} --> Giza["Giza · الجيزة"]
    Finish -->|"Later-night second door"| Signal["Giza · اخر ندا"]
    Giza --> Receipt["Ending and receipt"]
    Signal --> Broadcast["Broadcast epilogue and receipt"]
```

## Geographic sketch

```text
                         NORTH

   WEST BANK               NILE                 EAST BANK
   Giza / pyramids      Zamalek island        Downtown / Islamic Cairo
                                                | two fictional rooftop sites
                                                | سطح الغية / السقالة
                                                |
                                              Maadi
                                                |
                                              Helwan

   Giza Governorate, farther south
   El-Shobak El-Gharbi · village in the Badrashin area
                         SOUTH
```

The drawing shows general geographic relationships. Campaign arrows represent gameplay choices. Central Cairo spans multiple dense maps, Maadi has more open villa roofs, Helwan uses a compact industrial map, and El-Shobak uses a shallow village map with canals, fields, and pigeon lofts. The two fictional sites have no fixed real-world addresses.

Geography references. [Cairo Governorate South Area](https://www.cairo.gov.eg/en/governorate-entities/areas/south-area/) · [Greater Cairo regional map](https://www.egyptarch.gov.eg/sites/default/files/pdf/Books/Cairo%20Contested_2517_0.pdf#page=15) · [Egyptian gazette listing El-Shobak El-Gharbi](https://mediadr.sis.gov.eg/bitstream/handle/123456789/17956/WQ269_20221203_0226.pdf?isAllowed=y&sequence=1#page=21)
