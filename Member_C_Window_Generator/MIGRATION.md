# Member C migration

The integration entry point is `RTL/window_generator.v` at the repository root. It is byte-for-byte identical to the archived V4.5 RTL. Compile it with one of the root `Unit_Test` files at a time for RTL simulation. The archived testbenches retain their original includes and GLS settings.

This directory keeps the standalone layout for the version history, testbenches, scripts, and synthesis evidence. V1 and V2 were copied from the Windows OneDrive workspace. V3 and V4 source and selected evidence came from the department workstation. Generated simulator caches, waveform dumps, and foundry cell models remain with the original workspaces. Use the department workstation's cell models for GLS. The legacy clone's differing baseline guide is retained under `Documentation/legacy_clone/`.

The original OneDrive directory and workstation files were preserved. Shared top-level integration and synthesis settings were left as provided by the cloned branch.
