# CARDINAL World Architect

CardinalWorldArchitect proposes deterministic location blueprints for ruins, dungeons, watchtowers, outposts and villages. It reuses the current NEXORA WorldLayout road and river geometry, checks world bounds and avoids existing building coordinates. Each blueprint carries a theme seed, architectural style, access requirements and a second validation result.

The module does not instantiate buildings, generate navigation, alter terrain or save new settlements. Those operations must be implemented by a game-owned factory using existing building/terrain systems and tested for collision, navigation, accessibility, persistence and performance before CARDINAL may execute them.
