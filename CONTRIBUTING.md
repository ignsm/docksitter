# Contributing

1. Create a branch from `main`.
2. Make the change. Put display geometry in `DockSitterCore` and cover it with a test.
3. Format the code and run the same checks as CI:

   ```sh
   swift format --in-place --recursive Package.swift Sources Tests
   swift format lint --strict --recursive Package.swift Sources Tests
   swift test
   ./scripts/build.sh
   ```

4. Open a pull request. For a Dock behaviour change, name your macOS version and display layout.

To add a language, copy `Resources/en.lproj` and translate the values.
