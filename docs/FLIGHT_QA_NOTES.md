# Flight and physics regression notes

- Flight visual hierarchy is intentionally nested under `HeroVisualRoot`; QA checks must resolve the nested body and outline paths.
- Vertical thrust uses a dedicated acceleration parameter so the hero can arrest climb and commit to a strong dive even after building lift.
- The descent regression test holds the descend input for 30 physics ticks and requires at least 0.35 m of vertical travel.
- CI results are the acceptance gate; no physical-device claims are made from software-rendered CI.
