# Ship Tank Photo Inspection App v2.0 (Android & iOS — Flutter)

All-in-one, offline-first marine inspection & reporting app built to match the exact **PHOTO REPORT.docx**, **DEMO PHOTO REPORT.pdf**, and **photo app.xlsx** workflow.

## Complete Workflow Built In
1. **Company Branding Setup:** Configure Company Name, Logo, Address, Phone, Email, and Website once—automatically stamped on every report cover page.
2. **Base Ship Details & Cover Photo:** Vessel Name, IMO, Vessel Cover Photo, Report Title (`PHOTO INSPECTION REPORT` / `STEEL ESTIMATION REPORT`), Ship Type, Class Society, Survey Type, Client, Place, Survey Dates, UTM Team/Technician, Means of Access, and editable **4-Stage Corrosion Introduction**.
3. **Space / Tank Builder (Exact `photo app.xlsx` Hierarchy):**
   - Space/Tank: `W.B.T. No.`, `C.O.T. No.`, `F.W.T. No.`, `Cargo Hold No.`, `Fore Peak Tank`, `Aft Peak Tank`, `Engine Room`, `Pump Room`, `Void Space`, `Main Deck`, `Superstructural Deck`, `Hatch Cover`, `Hatch Cover Internals`, `Side Hatch Coaming`, `Aft Hatch Coaming`, `Fwd Hatch Coaming`, `Side Shell`, `Bottom Shell` (+ Custom).
   - Number: `1` to `12`, `-` (+ Custom).
   - Side: `PORT`, `STBD`, `CENTRE`, `FWD`, `AFT`, `-` (+ Custom).
4. **Rapid 1:1 Square Tank Capture & Vector Annotation Editor:**
   - Locked **1:1 square viewfinder** with dark-tank torch toggle and gallery 1:1 import.
   - Non-destructive vector tools: **Marker, Arrow, Circle, Square** + Color & Stroke controls + Undo / Redo / Clear.
   - Exact `photo app.xlsx` dropdowns (every dropdown has `+ Custom / Type New...`):
     - **Structural Member:** `Web Frame`, `Trans. Bhd`, `Horizontal Stringer`, `Longitudinal Bhd`, `Trans. Floor`, `Sloping Plate`, `Hopper Tank Sloping Plate`, `Inner Bottom` + full hull schematic members.
     - **No. / Frame Range:** Manual typing with real-time auto-suggestions (`45`, `FR 40-45`, `BET. 11 & 12`).
     - **Optional Sub-Element:** `Plating`, `Stiffener`, `Longitudinal`, `Bracket`, `Weld Seam`, etc.
     - **Finding:** `Edge thin down`, `Hole`, `Crack`, `Wasted`, `Deep Pitting`, `Dent`, `Coating breakdown`, `Found Corrosion`, `Buckled`, `Doubler fitted`.
   - **4-Stage Grading:** Stage 1 (`superficial` — Green), Stage 2 (`progressing` — Green), Stage 3 (`excessive` — Red), Stage 4 (`wastage` — Red).
   - **Auto-Composed Remarks** under photo + **Save & Next Photo** button for fast tank walks + explicit **Back buttons** with auto-save draft protection on every screen.
5. **Identical On-Device Word (`.docx`) & PDF (`.pdf`) Export:**
   - Page 1: Branded Cover Page with Vessel Photo & Particulars.
   - Page 2: Auto-numbered Table of Contents.
   - Page 3: `PHOTO INSPECTION REPORT` Introduction & 4-Stage definitions.
   - Pages 4+: Tank Header Bar (`WBT NO. 1 PORT` | `Date`), selectable **2x3 (6 photos/page)** or **2x2 (4 photos/page)** locked square grids with Green/Red borders + status dot indicators, Stage labels, and remarks underneath.
   - Choose from all available image-quality and grid-layout options, preview the generated file in a compatible app, then share it.

## Quick Setup (Windows / Linux / macOS)
```bash
cd ship_tank_inspector_v2
flutter create . --platforms=android,ios
flutter pub get
```

### Add Camera Permissions
- **Android (`android/app/src/main/AndroidManifest.xml`):**
  ```xml
  <uses-permission android:name="android.permission.CAMERA" />
  <uses-permission android:name="android.permission.FLASHLIGHT" />
  ```
- **iOS (`ios/Runner/Info.plist`):**
  ```xml
  <key>NSCameraUsageDescription</key>
  <string>Camera access is required to capture 1:1 square ship inspection photos.</string>
  <key>NSPhotoLibraryUsageDescription</key>
  <string>Photo library access is required to select vessel and tank photos.</string>
  ```

### Run & Build Release
```bash
flutter run
flutter build apk --release
```
