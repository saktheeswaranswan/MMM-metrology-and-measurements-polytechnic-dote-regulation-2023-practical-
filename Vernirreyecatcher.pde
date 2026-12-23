// ============================================================================
// 3D VERNIER CALIPER SIMULATOR FOR APDE (Processing for Android - P3D)
// Complete single-file sketch: no external assets, fonts, or permissions.
//
// Features:
//  - True 3D Vernier caliper (all textbook Fig. 1.3 parts + depth blade)
//  - 50-Div (1.0 mm MSD) & 25-Div (0.5 mm MSD) scale toggle (LC = 0.02 mm)
//  - Hard physical collision stop at every object (Outside, Inside ID, Depth)
//  - Smooth AUTO TOUCH animation + Locking Screw + Fine Adj. Screw animation
//  - Toggleable 2-LINE ZONE (Gap fraction + 5-div zone + 2-line bracket check)
//  - Animated blinking Observer Eye in BOTH 2D Loupe & 3D scene
//  - Dedicated Left <-> Right Eye Scan Slider (+ drag directly inside Loupe!)
//  - Toggleable EYE GUIDE (4-step auto reveal showing how to move your eye)
//  - Toggleable Blinking Coincidence highlight in BOTH 3D & 2D Magnified Loupe
//  - Zero Error simulator (0.00, +0.06, -0.04 mm) with exact integer math
//  - Built-in Ex. No. 1 Tabulation modal (MSR, VSC, VSR, TR, Avg, Digital V2)
//  - 3D Part Callouts overlay + responsive landscape touch controls
// ============================================================================

import java.util.ArrayList;

// ---------- MEASUREMENT MODES ----------
final int MODE_FREE    = 0;
final int MODE_OUTSIDE = 1;
final int MODE_INSIDE  = 2;
final int MODE_DEPTH   = 3;

// ---------- GEOMETRY CONSTANTS (1 unit = 1 mm) ----------
final float LC             = 0.02f;
final float BEAM_START_X   = -14.0f;
final float BEAM_END_X     = 172.0f;
final float BEAM_TOP_Y     = -11.0f;
final float BEAM_BOT_Y     = 11.0f;
final float BEAM_HALF_Z    = 2.2f;
final float SCALE_ORIGIN_X = 14.0f;   // Main 0 & Vernier 0 when closed & ZE=0
final float MAX_OPENING    = 82.0f;
final float MAX_MAIN_MM    = 140.0f;

// ---------- RESPONSIVE UI SCALE ----------
float uiS = 1.0f;

// ---------- CALIPER STATE ----------
boolean is50Div          = true;      // true: 1mm/50div, false: 0.5mm/25div
float jawOpening         = 42.32f;    // actual physical gap in mm
float zeroError          = 0.00f;     // 0.00, +0.06, -0.04
boolean isLocked         = false;
boolean isTouching       = false;
boolean autoClosing      = false;
boolean showCoincidence  = false;     // blinking exact coincidence reveal
boolean showZoneHint     = true;      // 2-line gap + 5-div zone + bracket lines
boolean showEyes         = true;      // animated blinking observer eye (2D & 3D)
boolean autoEyeGuide     = false;     // 4-step guided eye movement demo
boolean showLoupe        = true;
boolean showParts        = false;
boolean showTable        = false;
boolean dragModeJaw      = true;      // true: drag slides jaw, false: orbits 3D

// ---------- COMPUTED READINGS & ZONE METRICS ----------
float msr              = 0.0f;
int   vsc              = 0;
float vsr              = 0.0f;
float observedReading  = 0.0f;
float correctedReading = 0.0f;
float coincideMainMm   = 0.0f;

float gapLeftMm        = 0.0f;
float gapRightMm       = 1.0f;
float gapFrac          = 0.0f;
int   zoneStartDiv     = 0;
int   zoneEndDiv       = 5;

// ---------- EYE SCAN & GUIDE ANIMATION STATE ----------
float  eyeScanDiv      = 0.0f;        // slider position [0 .. divCount]
float  eyeViewMm       = 28.32f;      // rendered Main Scale X of eye sightline
float  eyeGuideStartMs = 0.0f;
int    eyeGuideStep    = 0;           // 0=Gap, 1=Zone, 2=Bracket, 3=Lock
String eyeGuideCaption = "";

// ---------- ANIMATION STATE ----------
float  contactFlash    = 0.0f;
float  lockAnim        = 0.0f;        // 0 = unlocked, 1 = locked
float  fineWheelAngle  = 0.0f;
String toastMsg        = "";
int    toastUntil      = 0;

// ---------- 3D CAMERA STATE ----------
float   camYaw         = -0.10f;
float   camPitch       = -0.10f;
float   camDist        = 148.0f;
float   camTargetX     = 68.0f;
float   camTargetY     = 11.0f;
float   camTargetZ     = 0.0f;

float   targetYaw      = -0.10f;
float   targetPitch    = -0.10f;
float   targetDist     = 148.0f;
float   targetCX       = 68.0f;
float   targetCY       = 11.0f;
float   targetCZ       = 0.0f;
boolean camLerping     = false;

// ---------- TOUCH INTERACTION ----------
boolean touchConsumedUI  = false;
boolean draggingSlider   = false;
boolean draggingEyeSlider = false;
boolean draggingEyeLoupe = false;

float sliderX, sliderY, sliderW, sliderH;
float eyeSliderX, eyeSliderY, eyeSliderW, eyeSliderH;
float loupeX, loupeY, loupeW, loupeH;

// ---------- SPECIMENS & TRIALS ----------
class Specimen {
  String name;
  String shortName;
  float size;
  float digitalVal;
  int mode;
  float heightMm;
  float thickMm;
  int col;

  Specimen(String n, String sn, float sz, float dv, int m, float h, float th, int c) {
    name = n;
    shortName = sn;
    size = sz;
    digitalVal = dv;
    mode = m;
    heightMm = h;
    thickMm = th;
    col = c;
  }
}

class TrialEntry {
  String specName;
  int trialNo;
  float msrVal;
  int vscVal;
  float vsrVal;
  float obsVal;
  float zeVal;
  float trueVal;
  float digVal;
  float devVal;

  TrialEntry(String sn, int tn, float m, int v, float vs, float ob, float z, float tr, float dg) {
    specName = sn;
    trialNo = tn;
    msrVal = m;
    vscVal = v;
    vsrVal = vs;
    obsVal = ob;
    zeVal = z;
    trueVal = tr;
    digVal = dg;
    devVal = abs(tr - dg);
  }
}

Specimen[] specimens;
int curSpec = 1; // Start on Fig. 1.4 Block (28.32 mm)
ArrayList<TrialEntry> trials = new ArrayList<TrialEntry>();

// ---------- BUTTONS ----------
class RectBtn {
  float x, y, w, h;
  String label;
  boolean active;

  RectBtn() {
    label = "";
    active = false;
  }

  void set(float bx, float by, float bw, float bh, String lbl) {
    x = bx;
    y = by;
    w = bw;
    h = bh;
    label = lbl;
  }

  boolean hit(float mx, float my) {
    return (mx >= x && mx <= x + w && my >= y && my <= y + h);
  }
}

// Top bar buttons
RectBtn btnScaleType = new RectBtn();
RectBtn btnPrevObj   = new RectBtn();
RectBtn btnObjDisp   = new RectBtn();
RectBtn btnNextObj   = new RectBtn();
RectBtn btnZE        = new RectBtn();
RectBtn btnParts     = new RectBtn();
RectBtn btnTable     = new RectBtn();

// Bottom Row 0 (Eye Scan & 2-Line Concentration controls)
RectBtn btnEyeLeft   = new RectBtn();
RectBtn btnEyeRight  = new RectBtn();
RectBtn btnEyes      = new RectBtn();
RectBtn btnZoneHint  = new RectBtn();
RectBtn btnEyeGuide  = new RectBtn();

// Bottom Row 1 step buttons (Jaw)
RectBtn btnStepM1    = new RectBtn();
RectBtn btnStepM02   = new RectBtn();
RectBtn btnStepP02   = new RectBtn();
RectBtn btnStepP1    = new RectBtn();

// Bottom Row 2 primary buttons
RectBtn btnReveal    = new RectBtn();
RectBtn btnAutoTouch = new RectBtn();
RectBtn btnLock      = new RectBtn();
RectBtn btnLoupe     = new RectBtn();
RectBtn btnDragMode  = new RectBtn();
RectBtn btnZoomOut   = new RectBtn();
RectBtn btnZoomIn    = new RectBtn();
RectBtn btnScaleCam  = new RectBtn();
RectBtn btnResetCam  = new RectBtn();
RectBtn btnLogTrial  = new RectBtn();

// Modal overlay buttons
RectBtn btnModalClose = new RectBtn();
RectBtn btnModalClear = new RectBtn();
RectBtn btnModalFill  = new RectBtn();

// ---------- 3D CALLOUT SCREEN PROJECTIONS ----------
String[] calloutLabels = {
  "Fixed Jaw",
  "Sliding Jaw",
  "Knife Edge (Inside)",
  "Locking Screw",
  "Rule / Main Scale",
  "Vernier Scale",
  "Fine Adj. Screw",
  "Depth Blade",
  "Work Piece"
};
float[]   calloutSX   = new float[9];
float[]   calloutSY   = new float[9];
boolean[] calloutShow = new boolean[9];

// ============================================================================
// PROCESSING LIFECYCLE
// ============================================================================
void settings() {
  fullScreen(P3D);
}

void setup() {
  orientation(LANDSCAPE);
  uiS = constrain(min(width / 1280.0f, height / 720.0f), 0.68f, 1.75f);
  initSpecimens();
  computeLayout();
  selectSpecimen(1); // Start with Fig. 1.4 Block ready to close and measure
  showToast("Slide EYE bar L<->R or tap EYE GUIDE to see how eyes move!");
}

void initSpecimens() {
  specimens = new Specimen[9];
  specimens[0] = new Specimen("Free Slide (Zero Check)", "Free Slide", 0.00f,  0.00f,  MODE_FREE,    0.00f,  0.00f,  color(130, 145, 165));
  specimens[1] = new Specimen("Fig. 1.4 Block (Theory)", "Fig 1.4 Blk", 28.32f, 28.32f, MODE_OUTSIDE, 22.00f, 12.00f, color(68, 130, 188));
  specimens[2] = new Specimen("MS Flat - Length",        "MS Flat L",   65.44f, 65.44f, MODE_OUTSIDE, 22.00f, 8.26f,  color(118, 132, 148));
  specimens[3] = new Specimen("MS Flat - Breadth",       "MS Flat B",   32.68f, 32.68f, MODE_OUTSIDE, 24.00f, 8.26f,  color(112, 126, 142));
  specimens[4] = new Specimen("MS Flat - Thickness",     "MS Flat T",   8.26f,  8.26f,  MODE_OUTSIDE, 24.00f, 18.00f, color(106, 120, 136));
  specimens[5] = new Specimen("Cyl. Bush - Outer Dia",   "Bush OD",     42.56f, 42.56f, MODE_OUTSIDE, 24.38f, 18.00f, color(206, 162, 86));
  specimens[6] = new Specimen("Cyl. Bush - Inner Dia",   "Bush ID",     24.38f, 24.38f, MODE_INSIDE,  42.56f, 14.00f, color(206, 162, 86));
  specimens[7] = new Specimen("Cyl. Bush - Length",      "Bush Len",    50.74f, 50.74f, MODE_OUTSIDE, 42.56f, 24.38f, color(198, 154, 78));
  specimens[8] = new Specimen("Cyl. Bush - Depth",       "Bush Depth",  50.74f, 50.74f, MODE_DEPTH,   42.56f, 24.38f, color(198, 154, 78));
}

void computeLayout() {
  float pad = 8.0f * uiS;
  float gap = 5.0f * uiS;

  // --- TOP BAR (height ~54*uiS) ---
  float topY = 7.0f * uiS;
  float topH = 40.0f * uiS;
  float usableTop = width - 2.0f * pad;
  float titleW = usableTop * 0.165f;
  float tx = pad + titleW + gap;

  float wScale = usableTop * 0.125f;
  float wPrev  = usableTop * 0.042f;
  float wObj   = usableTop * 0.215f;
  float wNext  = usableTop * 0.042f;
  float wZE    = usableTop * 0.112f;
  float wParts = usableTop * 0.088f;
  float wTable = usableTop * 0.095f;

  float rem = usableTop - titleW - gap * 7.0f;
  float sumW = wScale + wPrev + wObj + wNext + wZE + wParts + wTable;
  float kTop = rem / sumW;
  wScale *= kTop; wPrev *= kTop; wObj *= kTop; wNext *= kTop;
  wZE *= kTop; wParts *= kTop; wTable *= kTop;

  btnScaleType.set(tx, topY, wScale, topH, ""); tx += wScale + gap;
  btnPrevObj.set(tx, topY, wPrev, topH, "<");    tx += wPrev + gap;
  btnObjDisp.set(tx, topY, wObj, topH, "");      tx += wObj + gap;
  btnNextObj.set(tx, topY, wNext, topH, ">");    tx += wNext + gap;
  btnZE.set(tx, topY, wZE, topH, "");            tx += wZE + gap;
  btnParts.set(tx, topY, wParts, topH, "PARTS"); tx += wParts + gap;
  btnTable.set(tx, topY, wTable, topH, "TABLE");

  // --- LOUPE (top-right, taller for Eye Track + 2-line arrows) ---
  loupeW = min(width * 0.48f, 590.0f * uiS);
  loupeH = 196.0f * uiS;
  loupeX = width - loupeW - 10.0f * uiS;
  loupeY = 58.0f * uiS;

  // --- BOTTOM ROW 0: Eye Scan Slider (L<->R) + Eye / 2-Line / Guide Toggles ---
  float r0Y = height - 140.0f * uiS;
  float r0H = 34.0f * uiS;
  float wEyeArrow = min(46.0f * uiS, width * 0.042f);
  float wEyesBtn  = min(114.0f * uiS, width * 0.095f);
  float wZoneBtn  = min(148.0f * uiS, width * 0.125f);
  float wGuideBtn = min(158.0f * uiS, width * 0.135f);

  float rightTogglesX = width - pad - wGuideBtn - gap - wZoneBtn - gap - wEyesBtn;
  btnEyes.set(rightTogglesX, r0Y, wEyesBtn, r0H, "");
  btnZoneHint.set(rightTogglesX + wEyesBtn + gap, r0Y, wZoneBtn, r0H, "");
  btnEyeGuide.set(rightTogglesX + wEyesBtn + gap + wZoneBtn + gap, r0Y, wGuideBtn, r0H, "");

  btnEyeLeft.set(pad, r0Y, wEyeArrow, r0H, "<");
  eyeSliderX = pad + wEyeArrow + gap;
  eyeSliderW = rightTogglesX - gap - wEyeArrow - gap - eyeSliderX;
  eyeSliderY = r0Y;
  eyeSliderH = r0H;
  btnEyeRight.set(eyeSliderX + eyeSliderW + gap, r0Y, wEyeArrow, r0H, ">");

  // --- BOTTOM ROW 1: Jaw Slider + Step Buttons ---
  float r1Y = height - 99.0f * uiS;
  float r1H = 38.0f * uiS;
  float wStep = min(84.0f * uiS, width * 0.072f);
  btnStepM1.set(pad, r1Y, wStep, r1H, "-1.0");
  btnStepM02.set(pad + wStep + gap, r1Y, wStep, r1H, "-0.02");
  btnStepP1.set(width - pad - wStep, r1Y, wStep, r1H, "+1.0");
  btnStepP02.set(width - pad - 2.0f * wStep - gap, r1Y, wStep, r1H, "+0.02");

  sliderX = btnStepM02.x + btnStepM02.w + 10.0f * uiS;
  sliderW = btnStepP02.x - 10.0f * uiS - sliderX;
  sliderY = r1Y;
  sliderH = r1H;

  // --- BOTTOM ROW 2: Primary Buttons ---
  float r2Y = height - 53.0f * uiS;
  float r2H = 44.0f * uiS;
  float[] weights = { 2.05f, 1.25f, 0.92f, 0.88f, 1.15f, 0.72f, 0.72f, 1.08f, 1.00f, 1.08f };
  float wTotal = 0.0f;
  for (int i = 0; i < weights.length; i++) wTotal += weights[i];
  float availR2 = width - 2.0f * pad - gap * (weights.length - 1);
  float bx = pad;
  RectBtn[] r2 = {
    btnReveal, btnAutoTouch, btnLock, btnLoupe, btnDragMode,
    btnZoomOut, btnZoomIn, btnScaleCam, btnResetCam, btnLogTrial
  };
  String[] lbls = {
    "", "AUTO TOUCH", "LOCK", "LOUPE", "",
    "ZOOM-", "ZOOM+", "SCALE CAM", "RESET CAM", "LOG TRIAL"
  };
  for (int i = 0; i < r2.length; i++) {
    float bw = availR2 * (weights[i] / wTotal);
    r2[i].set(bx, r2Y, bw, r2H, lbls[i]);
    bx += bw + gap;
  }

  // --- MODAL BUTTONS ---
  float mw = width * 0.92f;
  float mh = height * 0.86f;
  float mx = (width - mw) * 0.5f;
  float my = (height - mh) * 0.5f;
  btnModalClose.set(mx + mw - 106.0f * uiS, my + 12.0f * uiS, 92.0f * uiS, 36.0f * uiS, "CLOSE");
  btnModalClear.set(mx + mw - 210.0f * uiS, my + 12.0f * uiS, 96.0f * uiS, 36.0f * uiS, "CLEAR");
  btnModalFill.set(mx + mw - 360.0f * uiS, my + 12.0f * uiS, 142.0f * uiS, 36.0f * uiS, "FILL SAMPLES");
}

// ============================================================================
// MAIN LOOP
// ============================================================================
void draw() {
  background(22, 29, 39);

  updateSimulation();

  // 1) 3D Scene pass
  draw3DScene();

  // 2) 2D HUD overlay pass (pixel-exact coordinates)
  hint(DISABLE_DEPTH_TEST);
  camera();
  perspective();
  noLights();
  rectMode(CORNER);

  drawHUD();

  if (showTable) {
    drawTableModal();
  }
}

// ============================================================================
// PHYSICS, COLLISION, EYE GUIDE & ANIMATION UPDATE
// ============================================================================
void updateSimulation() {
  if (contactFlash > 0.0f) {
    contactFlash = max(0.0f, contactFlash - 0.025f);
  }

  float lockTarget = isLocked ? 1.0f : 0.0f;
  lockAnim = lerp(lockAnim, lockTarget, 0.22f);

  if (camLerping) {
    camYaw     = lerp(camYaw, targetYaw, 0.16f);
    camPitch   = lerp(camPitch, targetPitch, 0.16f);
    camDist    = lerp(camDist, targetDist, 0.16f);
    camTargetX = lerp(camTargetX, targetCX, 0.16f);
    camTargetY = lerp(camTargetY, targetCY, 0.16f);
    camTargetZ = lerp(camTargetZ, targetCZ, 0.16f);
    if (abs(camDist - targetDist) < 0.2f && abs(camYaw - targetYaw) < 0.004f && abs(camTargetX - targetCX) < 0.2f) {
      camYaw = targetYaw;
      camPitch = targetPitch;
      camDist = targetDist;
      camTargetX = targetCX;
      camTargetY = targetCY;
      camTargetZ = targetCZ;
      camLerping = false;
    }
  }

  if (autoClosing) {
    Specimen sp = specimens[curSpec];
    if (isLocked) {
      autoClosing = false;
      showToast("Unlock jaw first!");
    } else if (sp.mode == MODE_FREE) {
      float next = jawOpening - 1.15f;
      if (next <= 0.0f) {
        jawOpening = 0.0f;
        autoClosing = false;
        isTouching = true;
        contactFlash = 1.0f;
        showToast("Jaws closed at 0.00 mm (ZE = " + fmtSigned2(zeroError) + " mm)");
      } else {
        jawOpening = next;
      }
      computeReadings();
    } else if (sp.mode == MODE_OUTSIDE) {
      float next = jawOpening - 0.90f;
      if (next <= sp.size) {
        jawOpening = sp.size;
        isTouching = true;
        autoClosing = false;
        contactFlash = 1.0f;
        showToast("TOUCHED & STOPPED at " + fmt2(sp.size) + " mm!");
      } else {
        jawOpening = next;
      }
      fineWheelAngle -= 0.15f;
      computeReadings();
    } else if (sp.mode == MODE_INSIDE || sp.mode == MODE_DEPTH) {
      float next = jawOpening + 0.90f;
      if (next >= sp.size) {
        jawOpening = sp.size;
        isTouching = true;
        autoClosing = false;
        contactFlash = 1.0f;
        showToast("TOUCHED & STOPPED at " + fmt2(sp.size) + " mm!");
      } else {
        jawOpening = next;
      }
      fineWheelAngle += 0.15f;
      computeReadings();
    }
  }

  updateEyeAnimation();
}

void updateEyeAnimation() {
  int   divCount = is50Div ? 50 : 25;
  float vsd      = is50Div ? 0.98f : 0.48f;
  float msd      = is50Div ? 1.00f : 0.50f;

  eyeScanDiv = constrain(eyeScanDiv, 0.0f, (float)divCount);

  if (!autoEyeGuide) {
    float desiredMm = observedReading + eyeScanDiv * vsd;
    eyeViewMm = lerp(eyeViewMm, desiredMm, 0.28f);

    int eyeK = constrain(round(eyeScanDiv), 0, divCount);
    float vMm = observedReading + eyeK * vsd;
    float nearMain = round(vMm / msd) * msd;
    float off = vMm - nearMain;

    if (abs(off) < 0.005f) {
      eyeGuideCaption = "div " + eyeK + ": STRAIGHT ALIGN (0.00 mm)";
    } else if (off > 0.0f) {
      eyeGuideCaption = "div " + eyeK + ": leans RIGHT -> look R";
    } else {
      eyeGuideCaption = "div " + eyeK + ": leans LEFT <- look L";
    }
    eyeGuideStep = -1;
    return;
  }

  // 4-step looping choreography: really how to move your eye
  float cycleMs = 13200.0f;
  float elapsed = (millis() - eyeGuideStartMs) % cycleMs;
  float targetMm = observedReading;

  int pct = round(gapFrac * 100.0f);
  String partStr = is50Div
    ? ("~" + round(gapFrac * 10.0f) + "/10")
    : ("~" + round(gapFrac * 5.0f) + "/5");

  float zoneMid = (zoneStartDiv + zoneEndDiv) * 0.5f;
  int leftB  = max(0, vsc - 1);
  int rightB = min(divCount, vsc + 1);

  if (elapsed < 3200.0f) {
    // Step 1/4: Check Vernier 0 position inside gap between 2 Main Scale lines
    eyeGuideStep = 0;
    float osc = 0.5f + 0.5f * sin((elapsed - 800.0f) * 0.0046f);
    if (elapsed < 900.0f) {
      eyeScanDiv = lerp(eyeScanDiv, 0.0f, 0.16f);
      targetMm = observedReading;
    } else {
      targetMm = lerp(gapLeftMm, gapRightMm, 0.5f * osc + 0.5f * gapFrac);
      eyeScanDiv = constrain((targetMm - observedReading) / vsd, 0.0f, (float)divCount);
    }
    eyeGuideCaption = "1/4 GAP: 0 is " + pct + "% (" + partStr + ") in [" + fmt2(gapLeftMm) + ".." + fmt2(gapRightMm) + "]";
  } else if (elapsed < 6000.0f) {
    // Step 2/4: Jump straight to the matching 5-division zone block
    eyeGuideStep = 1;
    float p = constrain((elapsed - 3200.0f) / 1450.0f, 0.0f, 1.0f);
    float ease = p * p * (3.0f - 2.0f * p);
    eyeScanDiv = lerp(0.0f, zoneMid, ease);
    targetMm = observedReading + eyeScanDiv * vsd;
    eyeGuideCaption = "2/4 ZONE: Jump to div " + zoneStartDiv + "-" + zoneEndDiv + " (skip rest!)";
  } else if (elapsed < 10200.0f) {
    // Step 3/4: Sweep Left <-> Right comparing the 2 bracketing lines
    eyeGuideStep = 2;
    float sub = elapsed - 6000.0f;
    if (sub < 1400.0f) {
      eyeScanDiv = lerp(eyeScanDiv, (float)leftB, 0.14f);
      eyeGuideCaption = (vsc == 0)
        ? "3/4 L-CHECK: div 0 sits dead on MSD"
        : "3/4 L-LINE: div " + leftB + " leans RIGHT ->";
    } else if (sub < 2800.0f) {
      eyeScanDiv = lerp(eyeScanDiv, (float)rightB, 0.14f);
      eyeGuideCaption = "3/4 R-LINE: div " + rightB + " leans LEFT <-";
    } else {
      float back = constrain((sub - 2800.0f) / 1400.0f, 0.0f, 1.0f);
      eyeScanDiv = lerp((float)rightB, (float)vsc, back * back * (3.0f - 2.0f * back));
      eyeGuideCaption = "3/4 CENTER: Between " + leftB + " & " + rightB + " -> div " + vsc;
    }
    targetMm = observedReading + eyeScanDiv * vsd;
  } else {
    // Step 4/4: Lock straight down (perpendicular / no parallax)
    eyeGuideStep = 3;
    eyeScanDiv = lerp(eyeScanDiv, (float)vsc, 0.18f);
    targetMm = observedReading + vsc * vsd;
    eyeGuideCaption = "4/4 LOCK: Straight down! NO PARALLAX (VSC=" + vsc + ")";
  }

  eyeViewMm = lerp(eyeViewMm, targetMm, 0.25f);
}

float getEyeBlinkAmount() {
  int phase = millis() % 3800;
  if (phase < 190) {
    return sin((phase / 190.0f) * PI);
  }
  return 0.0f;
}

void selectSpecimen(int idx) {
  curSpec = (idx + specimens.length) % specimens.length;
  Specimen sp = specimens[curSpec];
  isLocked = false;
  autoClosing = false;
  isTouching = false;
  contactFlash = 0.0f;

  if (sp.mode == MODE_FREE) {
    jawOpening = 0.0f;
    isTouching = true;
    setCamTarget(-0.10f, -0.10f, 148.0f, 68.0f, 10.0f, 0.0f);
  } else if (sp.mode == MODE_OUTSIDE) {
    jawOpening = min(MAX_OPENING, sp.size + 14.0f);
    float cy = (curSpec == 5 || curSpec == 7) ? 16.0f : 11.0f;
    setCamTarget(-0.10f, -0.10f, 152.0f, 68.0f, cy, 0.0f);
  } else if (sp.mode == MODE_INSIDE) {
    jawOpening = constrain(sp.size - 10.0f, 6.0f, sp.size - 2.0f);
    setCamTarget(-0.08f, -0.06f, 158.0f, 38.0f, -15.0f, 0.0f);
  } else if (sp.mode == MODE_DEPTH) {
    jawOpening = 12.0f;
    setCamTarget(-0.18f, -0.16f, 134.0f, 156.0f, 4.0f, 0.0f);
  }
  computeReadings();
  eyeScanDiv = 0.0f;
  eyeViewMm = observedReading;
  if (autoEyeGuide) eyeGuideStartMs = millis();
}

void setCamTarget(float yw, float pt, float dst, float cx, float cy, float cz) {
  targetYaw = yw;
  targetPitch = pt;
  targetDist = dst;
  targetCX = cx;
  targetCY = cy;
  targetCZ = cz;
  camLerping = true;
}

float applyJawOpening(float desired) {
  if (isLocked) {
    showToast("JAW LOCKED! Tap LOCK to unlock");
    return jawOpening;
  }

  float next = round(desired / LC) * LC;
  next = constrain(next, 0.0f, MAX_OPENING);

  Specimen sp = specimens[curSpec];
  boolean hit = false;

  if (sp.mode == MODE_FREE) {
    if (next <= 0.0001f) {
      next = 0.0f;
      hit = true;
    }
  } else if (sp.mode == MODE_OUTSIDE) {
    if (next <= sp.size + 0.0001f) {
      next = sp.size;
      hit = true;
    }
  } else if (sp.mode == MODE_INSIDE || sp.mode == MODE_DEPTH) {
    if (next >= sp.size - 0.0001f) {
      next = sp.size;
      hit = true;
    }
  }

  if (hit && !isTouching) {
    contactFlash = 1.0f;
    autoClosing = false;
    if (sp.mode == MODE_FREE) {
      showToast("Jaws closed! Check Zero Error = " + fmtSigned2(zeroError) + " mm");
    } else {
      showToast("STOPPED AT OBJECT! Contact = " + fmt2(sp.size) + " mm");
    }
  }

  float delta = next - jawOpening;
  if (abs(delta) > 0.001f) {
    fineWheelAngle += delta * 2.5f;
  }

  isTouching = hit;
  jawOpening = next;
  computeReadings();
  return jawOpening;
}

void computeReadings() {
  float rawObs = jawOpening + zeroError;
  int totalSteps = round(rawObs / LC);
  int divCount = is50Div ? 50 : 25;
  float msdVal = is50Div ? 1.0f : 0.5f;
  float vsdVal = is50Div ? 0.98f : 0.48f;

  if (totalSteps >= 0) {
    int msdUnits = totalSteps / divCount;
    vsc = totalSteps % divCount;
    msr = msdUnits * msdVal;
    vsr = vsc * LC;
    observedReading = totalSteps * LC;
  } else {
    int negSteps = -totalSteps;
    int q = negSteps / divCount;
    int rem = negSteps % divCount;
    if (rem == 0) {
      msr = -q * msdVal;
      vsc = 0;
    } else {
      msr = -(q + 1) * msdVal;
      vsc = divCount - rem;
    }
    vsr = vsc * LC;
    observedReading = totalSteps * LC;
  }

  coincideMainMm = observedReading + vsc * vsdVal;
  correctedReading = observedReading - zeroError;

  // Division-parts gap & 5-division zone block
  gapLeftMm    = msr;
  gapRightMm   = msr + msdVal;
  gapFrac      = constrain((observedReading - gapLeftMm) / msdVal, 0.0f, 1.0f);
  zoneStartDiv = (vsc / 5) * 5;
  zoneEndDiv   = min(divCount, zoneStartDiv + 5);

  eyeScanDiv = constrain(eyeScanDiv, 0.0f, (float)divCount);
}

// ============================================================================
// 3D SCENE RENDERING
// ============================================================================
void draw3DScene() {
  hint(ENABLE_DEPTH_TEST);

  // Near plane = 2.0f prevents clipping when zoomed close to scales
  perspective(PI / 3.0f, (float)width / (float)height, 2.0f, 1500.0f);

  float ex = camTargetX + camDist * sin(camYaw) * cos(camPitch);
  float ey = camTargetY + camDist * sin(camPitch);
  float ez = camTargetZ + camDist * cos(camYaw) * cos(camPitch);
  camera(ex, ey, ez, camTargetX, camTargetY, camTargetZ, 0.0f, 1.0f, 0.0f);

  // Three-point studio lighting
  ambientLight(118, 126, 138);
  directionalLight(235, 240, 250, -0.35f, 0.45f, -0.82f);
  directionalLight(165, 178, 198,  0.65f, -0.25f, -0.55f);
  directionalLight(90,  104, 124,  0.00f, -0.60f,  0.75f);

  float blinkWave = 0.5f + 0.5f * sin(millis() * 0.013f);
  boolean blinkOn = ((millis() / 230) % 2) == 0;

  drawMainBeamAndFixedJaws();
  drawMainScale3D(blinkOn);
  drawDepthBlade();
  drawSlidingVernierHead(blinkOn, blinkWave);
  drawSpecimenAndContact(blinkWave);

  if (showZoneHint) {
    drawZoneOverlay3D();
  }
  if (showEyes) {
    drawObserverEye3D();
  }

  if (showParts) {
    recordCalloutPositions();
  }
}

void drawMainBeamAndFixedJaws() {
  noStroke();
  fill(210, 217, 226);
  float beamW = BEAM_END_X - BEAM_START_X;
  float beamH = BEAM_BOT_Y - BEAM_TOP_Y;
  drawBox((BEAM_START_X + BEAM_END_X) * 0.5f, 0.0f, 0.0f, beamW, beamH, BEAM_HALF_Z * 2.0f);

  fill(175, 184, 196);
  drawBox((BEAM_START_X + BEAM_END_X) * 0.5f, BEAM_TOP_Y - 0.15f, 0.0f, beamW, 0.4f, BEAM_HALF_Z * 1.92f);
  drawBox((BEAM_START_X + BEAM_END_X) * 0.5f, BEAM_BOT_Y + 0.15f, 0.0f, beamW, 0.4f, BEAM_HALF_Z * 1.92f);

  fill(92, 100, 112);
  drawBox((BEAM_START_X + BEAM_END_X) * 0.5f, 0.0f, -BEAM_HALF_Z - 0.05f, beamW - 2.0f, 3.6f, 0.35f);

  fill(198, 206, 216);
  drawTaperedJawFixed();

  fill(188, 198, 210);
  drawKnifeEdgeFixed();

  pushMatrix();
  translate(128.0f, -5.2f, BEAM_HALF_Z + 0.16f);
  scale(0.085f);
  fill(65, 76, 92);
  textAlign(LEFT, CENTER);
  textSize(28);
  text(is50Div ? "LC 0.02mm  50-DIV" : "LC 0.02mm  25-DIV", 0, 0);
  popMatrix();
}

void drawTaperedJawFixed() {
  float zF = BEAM_HALF_Z;
  float zB = -BEAM_HALF_Z;
  drawBox(-7.0f, 20.5f, 0.0f, 14.0f, 19.0f, BEAM_HALF_Z * 2.0f);
  drawExtrudedQuad(-14.0f, 30.0f, 0.0f, 30.0f, 0.0f, 64.0f, -3.5f, 64.0f, zB, zF);
  fill(238, 242, 248);
  drawBox(-0.18f, 37.5f, 0.0f, 0.36f, 53.0f, BEAM_HALF_Z * 1.98f);
}

void drawTaperedJawSliding(float d) {
  float zF = BEAM_HALF_Z;
  float zB = -BEAM_HALF_Z;
  fill(198, 206, 216);
  drawBox(d + 7.0f, 20.5f, 0.0f, 14.0f, 19.0f, BEAM_HALF_Z * 2.0f);
  drawExtrudedQuad(d, 30.0f, d + 14.0f, 30.0f, d + 3.5f, 64.0f, d, 64.0f, zB, zF);
  fill(238, 242, 248);
  drawBox(d + 0.18f, 37.5f, 0.0f, 0.36f, 53.0f, BEAM_HALF_Z * 1.98f);
}

void drawKnifeEdgeFixed() {
  float zF = BEAM_HALF_Z * 0.92f;
  float zB = 0.12f;
  drawBox(-4.5f, -13.2f, 0.0f, 9.0f, 4.4f, BEAM_HALF_Z * 1.95f);
  drawExtrudedQuad(0.0f, -47.0f, 1.3f, -47.0f, 5.2f, -11.0f, 0.0f, -11.0f, zB, zF);
  fill(242, 246, 252);
  drawBox(0.18f, -29.0f, (zF + zB) * 0.5f, 0.36f, 36.0f, zF - zB);
}

void drawKnifeEdgeSliding(float d) {
  float zF = -0.12f;
  float zB = -BEAM_HALF_Z * 0.92f;
  fill(188, 198, 210);
  drawBox(d + 4.0f, -13.5f, -BEAM_HALF_Z * 0.55f, 8.0f, 4.8f, BEAM_HALF_Z * 1.1f);
  drawExtrudedQuad(d - 1.3f, -47.0f, d, -47.0f, d, -11.0f, d - 5.2f, -11.0f, zB, zF);
  fill(242, 246, 252);
  drawBox(d - 0.18f, -29.0f, (zF + zB) * 0.5f, 0.36f, 36.0f, zF - zB);
}

void drawDepthBlade() {
  float bladeLen = 152.0f;
  float tipX = BEAM_END_X + jawOpening;
  fill(158, 168, 182);
  drawBox(tipX - bladeLen * 0.5f, 0.0f, -BEAM_HALF_Z - 0.65f, bladeLen, 2.5f, 0.95f);
  fill(238, 244, 252);
  drawBox(tipX - 0.25f, 0.0f, -BEAM_HALF_Z - 0.65f, 0.5f, 2.5f, 0.98f);
}

void drawMainScale3D(boolean blinkOn) {
  float zTick = BEAM_HALF_Z + 0.15f;
  float yBase = 10.25f;
  int totalTicks = is50Div ? round(MAX_MAIN_MM) : round(MAX_MAIN_MM * 2.0f);
  float msdVal = is50Div ? 1.0f : 0.5f;

  fill(35, 42, 52);
  drawBox(SCALE_ORIGIN_X + MAX_MAIN_MM * 0.5f, yBase + 0.12f, zTick, MAX_MAIN_MM + 4.0f, 0.22f, 0.08f);

  noStroke();
  for (int i = 0; i <= totalTicks; i++) {
    float mm = i * msdVal;
    float x = SCALE_ORIGIN_X + mm;

    boolean isCm = (abs(mm - round(mm / 10.0f) * 10.0f) < 0.01f);
    boolean isHalfCm = (!isCm && abs(mm - round(mm / 5.0f) * 5.0f) < 0.01f);
    boolean isWholeMm = (!isCm && !isHalfCm && abs(mm - round(mm)) < 0.01f);

    float h = isCm ? 8.2f : (isHalfCm ? 6.2f : (isWholeMm ? 4.5f : 2.8f));
    float hw = isCm ? 0.14f : 0.09f;
    float zOff = zTick;

    int col = color(26, 30, 38);
    if (showCoincidence) {
      if (abs(mm - coincideMainMm) < 0.02f) {
        col = blinkOn ? color(255, 232, 0) : color(255, 50, 50);
        hw = 0.28f;
        h += 1.4f;
        zOff = zTick + 0.22f;
      } else if (msr >= 0.0f && abs(mm - msr) < 0.02f) {
        col = color(0, 226, 255);
        hw = 0.24f;
        h += 0.9f;
        zOff = zTick + 0.18f;
      }
    }

    fill(col);
    drawBox(x, yBase - h * 0.5f, zOff, hw * 2.0f, h, 0.08f);

    if (isCm) {
      int cmVal = round(mm / 10.0f);
      pushMatrix();
      translate(x, yBase - 11.2f, zTick + 0.08f);
      scale(0.115f);
      fill(22, 26, 34);
      textAlign(CENTER, CENTER);
      textSize(34);
      text(str(cmVal), 0, 0);
      popMatrix();
    }
  }
}

float bevelZ(float y) {
  float t = constrain((y - 10.6f) / (21.5f - 10.6f), 0.0f, 1.0f);
  return lerp(BEAM_HALF_Z + 0.16f, BEAM_HALF_Z + 2.3f, t);
}

void drawSlidingVernierHead(boolean blinkOn, float blinkWave) {
  float d = jawOpening + zeroError;
  float j = jawOpening;

  drawTaperedJawSliding(j);
  drawKnifeEdgeSliding(j);

  float headLeft  = j + 4.0f;
  float headRight = j + (is50Div ? 73.0f : 36.0f);
  float headW     = headRight - headLeft;
  float headCX    = (headLeft + headRight) * 0.5f;

  fill(178, 188, 200);
  drawBox(headCX, 0.0f, -BEAM_HALF_Z - 1.5f, headW, 28.0f, 2.5f);
  fill(192, 201, 212);
  drawBox(headCX, BEAM_TOP_Y - 2.2f, 0.5f, headW, 4.4f, BEAM_HALF_Z * 2.4f + 2.0f);

  fill(204, 212, 222);
  drawBox(headLeft + 3.0f, 16.0f, BEAM_HALF_Z + 1.2f, 6.0f, 12.0f, 2.8f);
  drawBox(headRight - 2.8f, 16.0f, BEAM_HALF_Z + 1.2f, 5.6f, 12.0f, 2.8f);

  float plateLeft  = d + SCALE_ORIGIN_X - 3.5f;
  float plateRight = d + SCALE_ORIGIN_X + (is50Div ? 52.5f : 15.5f);
  drawVernierBevelPlate(plateLeft, plateRight);

  drawVernierScale3D(d, blinkOn, blinkWave);
  drawLockingScrew(j + 20.0f, BEAM_TOP_Y - 4.4f);
  drawFineAdjustmentAssembly(headRight);
}

void drawVernierBevelPlate(float xL, float xR) {
  float yTop = 10.6f;
  float yBot = 21.5f;
  float zTop = bevelZ(yTop);
  float zBot = bevelZ(yBot);
  float zBack = BEAM_HALF_Z + 0.02f;

  fill(222, 228, 236);
  beginShape(QUADS);
  vertex(xL, yTop, zTop);
  vertex(xR, yTop, zTop);
  vertex(xR, yBot, zBot);
  vertex(xL, yBot, zBot);
  endShape();

  fill(176, 185, 198);
  drawBox((xL + xR) * 0.5f, yBot + 1.0f, (zBack + zBot) * 0.5f, xR - xL, 2.0f, zBot - zBack);

  fill(186, 195, 206);
  beginShape(TRIANGLES);
  vertex(xL, yTop, zBack); vertex(xL, yTop, zTop); vertex(xL, yBot, zBot);
  vertex(xL, yTop, zBack); vertex(xL, yBot, zBot); vertex(xL, yBot, zBack);
  vertex(xR, yTop, zTop);  vertex(xR, yTop, zBack); vertex(xR, yBot, zBack);
  vertex(xR, yTop, zTop);  vertex(xR, yBot, zBack); vertex(xR, yBot, zBot);
  endShape();
}

void drawVernierScale3D(float d, boolean blinkOn, float blinkWave) {
  int divCount = is50Div ? 50 : 25;
  float vsd = is50Div ? 0.98f : 0.48f;
  float yTop = 10.65f;

  noStroke();
  for (int k = 0; k <= divCount; k++) {
    float x = SCALE_ORIGIN_X + d + k * vsd;
    boolean isMajor = (k % 5 == 0);
    boolean isLbl   = is50Div ? (k % 10 == 0) : (k % 5 == 0);
    float len = isMajor ? 5.6f : 3.6f;
    float hw  = isMajor ? 0.13f : 0.085f;
    float zExtra = 0.14f;

    int col = color(20, 26, 36);
    if (showCoincidence) {
      if (k == vsc) {
        col = blinkOn ? color(255, 232, 0) : color(255, 46, 46);
        hw = 0.28f;
        len += 1.4f;
        zExtra = 0.34f;
      } else if (k == 0) {
        col = color(0, 226, 255);
        hw = 0.22f;
        len += 0.9f;
        zExtra = 0.28f;
      }
    }

    float yBot = yTop + len;
    float zT = bevelZ(yTop) + zExtra;
    float zB = bevelZ(yBot) + zExtra;

    fill(col);
    beginShape(QUADS);
    vertex(x - hw, yTop, zT);
    vertex(x + hw, yTop, zT);
    vertex(x + hw, yBot, zB);
    vertex(x - hw, yBot, zB);
    endShape();

    if (isLbl) {
      float ly = 18.6f;
      pushMatrix();
      translate(x, ly, bevelZ(ly) + 0.22f);
      rotateX(0.194f);
      scale(is50Div ? 0.082f : 0.070f);
      fill((showCoincidence && k == vsc) ? (blinkOn ? color(255, 230, 0) : color(255, 65, 65)) : color(24, 30, 40));
      textAlign(CENTER, CENTER);
      textSize(30);
      text(str(is50Div ? (k / 5) : k), 0, 0);
      popMatrix();
    }
  }

  if (showCoincidence) {
    float cx = SCALE_ORIGIN_X + coincideMainMm;
    float alpha = 155.0f + 100.0f * blinkWave;
    fill(blinkOn ? color(255, 238, 0, alpha) : color(255, 60, 60, alpha));

    drawBox(cx, 6.3f, BEAM_HALF_Z + 0.48f, 0.56f, 8.6f, 0.14f);

    float hw = 0.28f;
    float yA = 10.6f;
    float yB = 21.2f;
    float zA = bevelZ(yA) + 0.42f;
    float zB = bevelZ(yB) + 0.42f;
    beginShape(QUADS);
    vertex(cx - hw, yA, zA);
    vertex(cx + hw, yA, zA);
    vertex(cx + hw, yB, zB);
    vertex(cx - hw, yB, zB);
    endShape();

    pushMatrix();
    translate(cx, 23.8f, bevelZ(21.5f) + 0.55f);
    fill(blinkOn ? color(255, 230, 0) : color(255, 60, 60));
    beginShape(TRIANGLES);
    vertex(0, -1.6f, 0);
    vertex(-1.4f, 0.9f, 0);
    vertex(1.4f, 0.9f, 0);
    endShape();
    popMatrix();

    if (msr >= 0.0f) {
      float mx = SCALE_ORIGIN_X + msr;
      fill(0, 226, 255, 220);
      pushMatrix();
      translate(mx, 1.3f, BEAM_HALF_Z + 0.55f);
      beginShape(TRIANGLES);
      vertex(0, 1.4f, 0);
      vertex(-1.1f, -0.8f, 0);
      vertex(1.1f, -0.8f, 0);
      endShape();
      popMatrix();
    }
  }
}

void drawZoneOverlay3D() {
  int   divCount = is50Div ? 50 : 25;
  float vsd      = is50Div ? 0.98f : 0.48f;
  float d        = observedReading;

  noStroke();

  // 1) Cyan gap band between the 2 Main Scale lines bracketing Vernier 0
  float gL = SCALE_ORIGIN_X + max(0.0f, gapLeftMm);
  float gR = SCALE_ORIGIN_X + max(0.0f, gapRightMm);
  if (gR > gL) {
    fill(0, 220, 255, 78);
    drawBox((gL + gR) * 0.5f, 6.2f, BEAM_HALF_Z + 0.25f, gR - gL, 8.2f, 0.08f);
  }

  // 2) Translucent blue/indigo 5-division Zone Band across bevel plate
  float zL = SCALE_ORIGIN_X + d + zoneStartDiv * vsd;
  float zR = SCALE_ORIGIN_X + d + zoneEndDiv * vsd;
  float yA = 10.65f;
  float yB = 21.1f;
  float zA = bevelZ(yA) + 0.24f;
  float zB = bevelZ(yB) + 0.24f;

  fill(90, 155, 255, 75);
  beginShape(QUADS);
  vertex(zL, yA, zA);
  vertex(zR, yA, zA);
  vertex(zR, yB, zB);
  vertex(zL, yB, zB);
  endShape();

  // Also echo zone band subtly across lower edge of Main Scale
  fill(90, 155, 255, 58);
  drawBox((zL + zR) * 0.5f, 8.4f, BEAM_HALF_Z + 0.25f, zR - zL, 3.8f, 0.08f);

  // 3) 2-Line bracket markers flanking current eye line
  int eyeK   = constrain(round(eyeScanDiv), 0, divCount);
  int leftB  = max(0, eyeK - 1);
  int rightB = min(divCount, eyeK + 1);
  int[] brackets = { leftB, rightB };

  fill(255, 130, 45, 215);
  for (int i = 0; i < brackets.length; i++) {
    int bk = brackets[i];
    if (bk == eyeK) continue;
    float bx = SCALE_ORIGIN_X + d + bk * vsd;
    float hw = 0.20f;
    beginShape(QUADS);
    vertex(bx - hw, yA, bevelZ(yA) + 0.36f);
    vertex(bx + hw, yA, bevelZ(yA) + 0.36f);
    vertex(bx + hw, 18.2f, bevelZ(18.2f) + 0.36f);
    vertex(bx - hw, 18.2f, bevelZ(18.2f) + 0.36f);
    endShape();
  }
}

void drawObserverEye3D() {
  int   eyeK    = constrain(round(eyeScanDiv), 0, is50Div ? 50 : 25);
  boolean exact = (eyeGuideStep == 3) || (!autoEyeGuide && eyeK == vsc && showCoincidence);
  int   beamCol = exact ? color(42, 255, 148, 220) : color(0, 224, 255, 195);

  float ex = SCALE_ORIGIN_X + eyeViewMm;
  float ey = -19.5f;
  float ez = BEAM_HALF_Z + 12.0f;

  // Vertical sight laser from eye straight down to scale tick
  stroke(beamCol);
  strokeWeight(1.8f);
  line(ex, ey + 2.8f, ez - 1.0f, ex, 10.6f, BEAM_HALF_Z + 0.45f);
  line(ex, 10.6f, BEAM_HALF_Z + 0.45f, ex, 17.5f, bevelZ(17.5f) + 0.38f);
  noStroke();

  // Subtle glowing target diamond at intersection
  fill(beamCol);
  drawBox(ex, 10.6f, BEAM_HALF_Z + 0.48f, 0.9f, 0.9f, 0.3f);

  // Stylized blinking 3D eye floating above the scale beam
  float blink = getEyeBlinkAmount();
  float openF = max(0.08f, 1.0f - blink);
  float hw = 5.4f;
  float hh = 2.9f * openF;

  pushMatrix();
  translate(ex, ey, ez);
  rotateX(-0.55f); // Angled downward toward the scale marks

  // Outer frame ring
  fill(exact ? color(42, 255, 148) : color(0, 210, 245));
  beginShape(TRIANGLE_FAN);
  vertex(0, 0, -0.3f);
  for (int i = 0; i <= 20; i++) {
    float a = TWO_PI * i / 20.0f;
    vertex(cos(a) * (hw + 0.9f), sin(a) * (hh + 0.85f), -0.3f);
  }
  endShape();

  // Sclera (white eye surface)
  fill(244, 248, 255);
  beginShape();
  for (int i = 0; i <= 12; i++) {
    float f = i / 12.0f;
    float x = lerp(-hw, hw, f);
    float y = -sin(f * PI) * hh;
    vertex(x, y, 0.0f);
  }
  for (int i = 12; i >= 0; i--) {
    float f = i / 12.0f;
    float x = lerp(-hw, hw, f);
    float y = sin(f * PI) * hh;
    vertex(x, y, 0.0f);
  }
  endShape(CLOSE);

  if (openF > 0.22f) {
    // Iris
    float irR = 1.9f * min(1.0f, openF * 1.25f);
    fill(exact ? color(24, 188, 118) : color(32, 138, 224));
    beginShape(TRIANGLE_FAN);
    vertex(0, 0.25f, 0.14f);
    for (int i = 0; i <= 16; i++) {
      float a = TWO_PI * i / 16.0f;
      vertex(cos(a) * irR, 0.25f + sin(a) * irR, 0.14f);
    }
    endShape();

    // Pupil
    float pR = irR * 0.52f;
    fill(14, 18, 26);
    beginShape(TRIANGLE_FAN);
    vertex(0, 0.25f, 0.24f);
    for (int i = 0; i <= 12; i++) {
      float a = TWO_PI * i / 12.0f;
      vertex(cos(a) * pR, 0.25f + sin(a) * pR, 0.24f);
    }
    endShape();

    // Glint
    fill(255);
    drawBox(0.55f, -0.3f, 0.32f, 0.55f, 0.55f, 0.1f);
  }

  popMatrix();
}

void drawLockingScrew(float x, float baseY) {
  float drop = lockAnim * 2.0f;
  int knobCol = isLocked ? color(238, 168, 42) : color(198, 206, 218);
  pushMatrix();
  translate(x, baseY + drop, 0.5f);
  rotateY(lockAnim * HALF_PI);

  fill(170, 176, 185);
  drawCylinderY(0.0f, -3.5f, 1.7f, 7.0f, 12);
  drawKnurledCapY(0.0f, -8.5f, 3.6f, 5.0f, 16, knobCol);
  fill(isLocked ? color(120, 40, 10) : color(75, 85, 98));
  drawBox(0.0f, -11.1f, 0.0f, 5.6f, 0.4f, 0.9f);
  popMatrix();
}

void drawFineAdjustmentAssembly(float headRight) {
  float clampX = headRight + 10.5f;
  fill(186, 194, 206);
  drawBox(clampX, 15.8f, 0.0f, 6.2f, 12.2f, BEAM_HALF_Z * 2.0f + 3.2f);
  drawKnurledCapY(clampX, 24.4f, 2.2f, 3.6f, 12, color(168, 176, 188));

  fill(140, 148, 160);
  drawBox((headRight + clampX) * 0.5f, 17.5f, BEAM_HALF_Z + 1.8f, clampX - headRight + 2.0f, 1.4f, 1.4f);

  pushMatrix();
  translate(headRight + 5.2f, 17.5f, BEAM_HALF_Z + 1.8f);
  rotateX(fineWheelAngle);
  drawKnurledWheelX(3.8f, 2.6f, 14, color(218, 192, 120));
  popMatrix();
}

// ============================================================================
// SPECIMEN OBJECTS & TOUCH CONTACT GLOW
// ============================================================================
float getOutsideSpecimenY() {
  return (curSpec == 5 || curSpec == 7) ? 46.0f : 40.0f;
}

void drawSpecimenAndContact(float blinkWave) {
  Specimen sp = specimens[curSpec];
  if (sp.mode == MODE_FREE) {
    if (isTouching) drawContactStripX(0.0f, 36.0f, 24.0f, 0.0f, 0.65f + 0.35f * blinkWave);
    return;
  }

  noStroke();
  float pulse = max(contactFlash, isTouching ? (0.55f + 0.45f * blinkWave) : 0.0f);

  if (sp.mode == MODE_OUTSIDE) {
    float cx = sp.size * 0.5f;
    float cy = getOutsideSpecimenY();

    if (curSpec == 5) {
      float oR = sp.size * 0.5f;
      float iR = sp.heightMm * 0.5f;
      pushMatrix();
      translate(cx, cy, 0.0f);
      fill(sp.col);
      drawHollowCylinderZ(oR, iR, sp.thickMm, 32);
      popMatrix();
    } else if (curSpec == 7) {
      float oR = sp.heightMm * 0.5f;
      float iR = sp.thickMm * 0.5f;
      pushMatrix();
      translate(cx, cy, 0.0f);
      fill(sp.col);
      drawHollowCylinderX(oR, iR, sp.size, 30);
      popMatrix();
    } else {
      fill(sp.col);
      drawBox(cx, cy, 0.0f, sp.size, sp.heightMm, sp.thickMm);
      fill(min(255, red(sp.col) + 28), min(255, green(sp.col) + 28), min(255, blue(sp.col) + 28));
      drawBox(cx, cy - sp.heightMm * 0.5f + 0.25f, 0.0f, sp.size - 0.5f, 0.5f, sp.thickMm - 0.5f);
    }

    if (isTouching || contactFlash > 0.05f) {
      drawContactStripX(0.0f, cy, 26.0f, 0.0f, pulse);
      drawContactStripX(sp.size, cy, 26.0f, 0.0f, pulse);
    }
  } else if (sp.mode == MODE_INSIDE) {
    float iR = sp.size * 0.5f;
    float oR = sp.heightMm * 0.5f;
    float cx = sp.size * 0.5f;
    float cy = -38.0f;

    pushMatrix();
    translate(cx, cy, 0.0f);
    fill(sp.col);
    drawHollowCylinderZ(oR, iR, sp.thickMm, 36);
    popMatrix();

    if (isTouching || contactFlash > 0.05f) {
      drawContactStripX(0.0f, cy, 18.0f, 0.0f, pulse);
      drawContactStripX(sp.size, cy, 18.0f, 0.0f, pulse);
    }
  } else if (sp.mode == MODE_DEPTH) {
    float oR = sp.heightMm * 0.5f;
    float iR = sp.thickMm * 0.5f;
    float zAxis = -BEAM_HALF_Z - 0.65f;
    float endX = BEAM_END_X + sp.size;

    pushMatrix();
    translate(BEAM_END_X + sp.size * 0.5f, 0.0f, zAxis);
    fill(sp.col);
    drawHollowCylinderX(oR, iR, sp.size, 32);
    popMatrix();

    fill(62, 68, 78);
    drawBox(endX + 4.0f, 0.0f, zAxis, 8.0f, 52.0f, 46.0f);
    fill(86, 94, 108);
    drawBox(endX + 0.15f, 0.0f, zAxis, 0.3f, 50.0f, 44.0f);

    if (isTouching || contactFlash > 0.05f) {
      drawContactStripX(endX, 0.0f, 20.0f, zAxis, pulse);
    }
  }
}

void drawContactStripX(float x, float cy, float h, float cz, float alphaFrac) {
  float a = constrain(alphaFrac, 0.0f, 1.0f) * 245.0f;
  fill(22, 255, 130, a);
  drawBox(x, cy, cz, 0.9f, h, 8.5f);
  fill(200, 255, 225, a * 0.55f);
  drawBox(x, cy, cz, 2.2f, h + 3.0f, 12.0f);
}

void recordCalloutPositions() {
  float j = jawOpening;
  float d = jawOpening + zeroError;
  Specimen sp = specimens[curSpec];
  float spCy = getOutsideSpecimenY();

  float[] px = {
    -7.0f,
    j + 7.0f,
    j - 1.5f,
    j + 20.0f,
    82.0f,
    d + SCALE_ORIGIN_X + (is50Div ? 24.0f : 6.0f),
    j + (is50Div ? 78.2f : 41.2f),
    BEAM_END_X + j * 0.55f,
    (sp.mode == MODE_DEPTH ? BEAM_END_X + sp.size * 0.5f : sp.size * 0.5f)
  };
  float[] py = {
    46.0f,
    46.0f,
    -38.0f,
    -24.0f,
    -11.0f,
    21.5f,
    17.5f,
    0.0f,
    (sp.mode == MODE_INSIDE ? -38.0f : (sp.mode == MODE_DEPTH ? 21.0f : spCy))
  };
  float[] pz = { 2.0f, 2.0f, -1.0f, 0.5f, 2.2f, 4.0f, 4.0f, -2.8f, 3.0f };

  for (int i = 0; i < 9; i++) {
    calloutSX[i] = screenX(px[i], py[i], pz[i]);
    calloutSY[i] = screenY(px[i], py[i], pz[i]);
    calloutShow[i] = (i != 8) || (sp.mode != MODE_FREE);
  }
}

// ============================================================================
// 3D PRIMITIVE HELPERS
// ============================================================================
void drawBox(float cx, float cy, float cz, float w, float h, float d) {
  pushMatrix();
  translate(cx, cy, cz);
  box(w, h, d);
  popMatrix();
}

void drawExtrudedQuad(float x0, float y0, float x1, float y1, float x2, float y2, float x3, float y3, float zB, float zF) {
  beginShape(QUADS);
  vertex(x0, y0, zF); vertex(x1, y1, zF); vertex(x2, y2, zF); vertex(x3, y3, zF);
  vertex(x1, y1, zB); vertex(x0, y0, zB); vertex(x3, y3, zB); vertex(x2, y2, zB);
  vertex(x1, y1, zF); vertex(x1, y1, zB); vertex(x2, y2, zB); vertex(x2, y2, zF);
  vertex(x0, y0, zB); vertex(x0, y0, zF); vertex(x3, y3, zF); vertex(x3, y3, zB);
  vertex(x0, y0, zB); vertex(x1, y1, zB); vertex(x1, y1, zF); vertex(x0, y0, zF);
  vertex(x3, y3, zF); vertex(x2, y2, zF); vertex(x2, y2, zB); vertex(x3, y3, zB);
  endShape();
}

void drawHollowCylinderZ(float oR, float iR, float len, int segs) {
  float hz = len * 0.5f;
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    float cx = cos(a) * oR;
    float cy = sin(a) * oR;
    vertex(cx, cy, -hz);
    vertex(cx, cy,  hz);
  }
  endShape();
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    float cx = cos(a) * iR;
    float cy = sin(a) * iR;
    vertex(cx, cy,  hz);
    vertex(cx, cy, -hz);
  }
  endShape();
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(cos(a) * oR, sin(a) * oR, hz);
    vertex(cos(a) * iR, sin(a) * iR, hz);
  }
  endShape();
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(cos(a) * iR, sin(a) * iR, -hz);
    vertex(cos(a) * oR, sin(a) * oR, -hz);
  }
  endShape();
}

void drawHollowCylinderX(float oR, float iR, float len, int segs) {
  float hx = len * 0.5f;
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(-hx, cos(a) * oR, sin(a) * oR);
    vertex( hx, cos(a) * oR, sin(a) * oR);
  }
  endShape();
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    vertex( hx, cos(a) * iR, sin(a) * iR);
    vertex(-hx, cos(a) * iR, sin(a) * iR);
  }
  endShape();
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(hx, cos(a) * oR, sin(a) * oR);
    vertex(hx, cos(a) * iR, sin(a) * iR);
  }
  endShape();
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(-hx, cos(a) * iR, sin(a) * iR);
    vertex(-hx, cos(a) * oR, sin(a) * oR);
  }
  endShape();
}

void drawCylinderY(float cx, float cy, float r, float h, int segs) {
  float hy = h * 0.5f;
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(cx + cos(a) * r, cy - hy, sin(a) * r);
    vertex(cx + cos(a) * r, cy + hy, sin(a) * r);
  }
  endShape();
}

void drawKnurledCapY(float cx, float cy, float r, float h, int segs, int baseCol) {
  float hy = h * 0.5f;
  float br = red(baseCol);
  float bg = green(baseCol);
  float bb = blue(baseCol);
  for (int i = 0; i < segs; i++) {
    float a0 = TWO_PI * i / segs;
    float a1 = TWO_PI * (i + 1) / segs;
    float shade = (i % 2 == 0) ? 1.0f : 0.72f;
    fill(br * shade, bg * shade, bb * shade);
    beginShape(QUADS);
    vertex(cx + cos(a0) * r, cy - hy, sin(a0) * r);
    vertex(cx + cos(a1) * r, cy - hy, sin(a1) * r);
    vertex(cx + cos(a1) * r, cy + hy, sin(a1) * r);
    vertex(cx + cos(a0) * r, cy + hy, sin(a0) * r);
    endShape();
  }
  fill(br, bg, bb);
  beginShape(TRIANGLE_FAN);
  vertex(cx, cy - hy, 0);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(cx + cos(a) * r, cy - hy, sin(a) * r);
  }
  endShape();
}

void drawKnurledWheelX(float r, float w, int segs, int baseCol) {
  float hx = w * 0.5f;
  float br = red(baseCol);
  float bg = green(baseCol);
  float bb = blue(baseCol);
  for (int i = 0; i < segs; i++) {
    float a0 = TWO_PI * i / segs;
    float a1 = TWO_PI * (i + 1) / segs;
    float shade = (i % 2 == 0) ? 1.0f : 0.70f;
    fill(br * shade, bg * shade, bb * shade);
    beginShape(QUADS);
    vertex(-hx, cos(a0) * r, sin(a0) * r);
    vertex( hx, cos(a0) * r, sin(a0) * r);
    vertex( hx, cos(a1) * r, sin(a1) * r);
    vertex(-hx, cos(a1) * r, sin(a1) * r);
    endShape();
  }
}

// ============================================================================
// 2D HUD OVERLAY
// ============================================================================
void drawHUD() {
  boolean blinkOn = ((millis() / 230) % 2) == 0;
  float blinkWave = 0.5f + 0.5f * sin(millis() * 0.013f);

  if (showParts && !showTable) {
    drawPartCalloutsOverlay();
  }

  // --- TOP BAR ---
  fill(14, 19, 28, 232);
  noStroke();
  rect(0, 0, width, 54.0f * uiS);
  stroke(58, 72, 94);
  strokeWeight(1.0f * uiS);
  line(0, 54.0f * uiS, width, 54.0f * uiS);

  noStroke();
  fill(0, 224, 255);
  textAlign(LEFT, CENTER);
  textSize(14.5f * uiS);
  text("VERNIER 3D", 12.0f * uiS, 19.0f * uiS);
  fill(170, 186, 208);
  textSize(10.5f * uiS);
  text("LC = 0.02 mm  |  APDE", 12.0f * uiS, 36.0f * uiS);

  // Dynamic button labels & active states
  btnScaleType.label = is50Div ? "50-DIV (1mm)" : "25-DIV (0.5mm)";
  btnObjDisp.label   = specimens[curSpec].shortName + (specimens[curSpec].mode == MODE_FREE ? "" : "  " + fmt2(specimens[curSpec].size));
  btnZE.label        = "ZE: " + fmtSigned2(zeroError);
  btnEyes.label      = showEyes ? "EYES: ON" : "EYES: OFF";
  btnZoneHint.label  = showZoneHint ? "2-LINE: ON" : "2-LINE ZONE";
  btnEyeGuide.label  = autoEyeGuide ? "GUIDE: ON" : "EYE GUIDE";
  btnReveal.label    = showCoincidence ? "COINCIDENCE: ON" : "REVEAL COINCIDENCE";
  btnDragMode.label  = dragModeJaw ? "DRAG: JAW" : "DRAG: ORBIT";
  btnLock.label      = isLocked ? "UNLOCK" : "LOCK";

  btnScaleType.active = !is50Div;
  btnParts.active     = showParts;
  btnTable.active     = showTable;
  btnEyes.active      = showEyes;
  btnZoneHint.active  = showZoneHint;
  btnEyeGuide.active  = autoEyeGuide;
  btnReveal.active    = showCoincidence;
  btnLock.active      = isLocked;
  btnLoupe.active     = showLoupe;
  btnAutoTouch.active = autoClosing;

  drawBtn(btnScaleType, color(42, 98, 178));
  drawBtn(btnPrevObj,   color(48, 62, 82));
  drawBtn(btnObjDisp,   color(32, 46, 66));
  drawBtn(btnNextObj,   color(48, 62, 82));
  drawBtn(btnZE,        zeroError == 0.0f ? color(52, 64, 82) : color(196, 122, 32));
  drawBtn(btnParts,     color(30, 138, 150));
  drawBtn(btnTable,     color(106, 78, 188));

  drawReadingCard(blinkOn);

  if (showLoupe) {
    drawMagnifiedLoupe(blinkOn, blinkWave);
  }

  // Toast notification
  if (millis() < toastUntil && toastMsg.length() > 0) {
    textSize(12.2f * uiS);
    float tw = textWidth(toastMsg) + 32.0f * uiS;
    float tx = (width - tw) * 0.5f;
    float ty = 62.0f * uiS;
    if (showLoupe && tx + tw > loupeX - 8.0f * uiS) {
      ty = loupeY + loupeH + 8.0f * uiS;
      tx = width - tw - 12.0f * uiS;
    }
    fill(isTouching ? color(14, 110, 66, 236) : color(28, 36, 52, 232));
    stroke(isTouching ? color(42, 255, 148) : color(92, 122, 165));
    strokeWeight(1.4f * uiS);
    rect(tx, ty, tw, 30.0f * uiS, 8.0f * uiS);
    fill(245, 250, 255);
    textAlign(CENTER, CENTER);
    text(toastMsg, tx + tw * 0.5f, ty + 15.0f * uiS);
  }

  // --- BOTTOM 3-ROW DOCK ---
  fill(14, 19, 28, 238);
  noStroke();
  rect(0, height - 148.0f * uiS, width, 148.0f * uiS);
  stroke(58, 72, 94);
  strokeWeight(1.0f * uiS);
  line(0, height - 148.0f * uiS, width, height - 148.0f * uiS);

  // Row 0: Eye Scan Slider + Eyes / 2-Line / Guide toggles
  drawBtn(btnEyeLeft,  color(52, 92, 128));
  drawEyeSlider();
  drawBtn(btnEyeRight, color(52, 92, 128));
  drawBtn(btnEyes,     color(30, 142, 168));
  drawBtn(btnZoneHint, color(88, 108, 212));
  drawBtn(btnEyeGuide, autoEyeGuide ? color(22, 178, 110) : color(36, 134, 98));

  // Row 1: Jaw Slider
  drawBtn(btnStepM1,  color(52, 66, 86));
  drawBtn(btnStepM02, color(42, 86, 120));
  drawJawSlider();
  drawBtn(btnStepP02, color(42, 86, 120));
  drawBtn(btnStepP1,  color(52, 66, 86));

  // Row 2: Primary Buttons
  int revCol = showCoincidence ? (blinkOn ? color(218, 168, 0) : color(205, 58, 48)) : color(204, 120, 18);
  drawBtn(btnReveal,    revCol);
  drawBtn(btnAutoTouch, color(22, 152, 96));
  drawBtn(btnLock,      isLocked ? color(198, 76, 46) : color(52, 66, 86));
  drawBtn(btnLoupe,     color(38, 112, 158));
  drawBtn(btnDragMode,  dragModeJaw ? color(40, 100, 138) : color(118, 76, 158));
  drawBtn(btnZoomOut,   color(48, 60, 78));
  drawBtn(btnZoomIn,    color(48, 60, 78));
  drawBtn(btnScaleCam,  color(58, 86, 118));
  drawBtn(btnResetCam,  color(58, 70, 88));
  drawBtn(btnLogTrial,  color(22, 132, 122));
}

void drawBtn(RectBtn b, int activeCol) {
  noStroke();
  if (b.active) {
    fill(activeCol);
    stroke(255, 255, 255, 185);
    strokeWeight(1.5f * uiS);
  } else {
    fill(red(activeCol) * 0.42f + 22, green(activeCol) * 0.42f + 28, blue(activeCol) * 0.42f + 38, 225);
    stroke(105, 124, 152, 140);
    strokeWeight(1.0f * uiS);
  }
  rect(b.x, b.y, b.w, b.h, 7.0f * uiS);

  fill(244, 248, 255);
  textAlign(CENTER, CENTER);
  float fSize = constrain(min(b.h * 0.36f, b.w * 0.145f), 9.0f * uiS, 13.8f * uiS);
  textSize(fSize);
  while (b.label.length() > 0 && textWidth(b.label) > b.w - 8.0f * uiS && fSize > 7.0f * uiS) {
    fSize -= 0.5f * uiS;
    textSize(fSize);
  }
  text(b.label, b.x + b.w * 0.5f, b.y + b.h * 0.5f - 0.5f * uiS);
}

void drawReadingCard(boolean blinkOn) {
  float cx = 10.0f * uiS;
  float cy = 58.0f * uiS;
  float cw = min(312.0f * uiS, width * 0.30f);
  float ch = 122.0f * uiS;

  fill(16, 22, 34, 224);
  stroke(isTouching ? color(40, 240, 138) : (showCoincidence ? color(255, 210, 40) : color(76, 94, 122)));
  strokeWeight(isTouching ? 1.8f * uiS : 1.1f * uiS);
  rect(cx, cy, cw, ch, 10.0f * uiS);

  String status = isTouching ? "CONTACT STOPPED" : (isLocked ? "JAW LOCKED" : (autoClosing ? "CLOSING..." : "SLIDING OPEN"));
  if (specimens[curSpec].mode == MODE_FREE && isTouching) status = "CLOSED AT ZERO";
  int sCol = isTouching ? color(38, 242, 142) : (isLocked ? color(255, 165, 50) : color(110, 200, 255));
  noStroke();
  fill(sCol);
  ellipse(cx + 16.0f * uiS, cy + 18.0f * uiS, 9.0f * uiS, 9.0f * uiS);
  textAlign(LEFT, CENTER);
  textSize(11.0f * uiS);
  text(status + "   |   " + (is50Div ? "50-DIV" : "25-DIV"), cx + 27.0f * uiS, cy + 17.5f * uiS);

  stroke(62, 76, 98);
  line(cx + 10.0f * uiS, cy + 31.0f * uiS, cx + cw - 10.0f * uiS, cy + 31.0f * uiS);

  if (showCoincidence) {
    textSize(12.2f * uiS);
    fill(0, 228, 255);
    text("MSR : " + (msr < 0.0f ? "< 0 (Neg ZE)" : fmt2(msr) + " mm"), cx + 12.0f * uiS, cy + 48.0f * uiS);

    fill(blinkOn ? color(255, 236, 0) : color(255, 92, 92));
    text("VSC : " + vsc + "  (VSR = " + fmt2(vsr) + " mm)", cx + 12.0f * uiS, cy + 68.0f * uiS);

    fill(205, 218, 236);
    text("Obs TR = " + fmt2(observedReading) + " mm   ZE = " + fmtSigned2(zeroError), cx + 12.0f * uiS, cy + 88.0f * uiS);

    fill(255, 230, 80);
    textSize(14.0f * uiS);
    text("Correct Reading = " + fmt2(correctedReading) + " mm", cx + 12.0f * uiS, cy + 108.0f * uiS);
  } else {
    fill(218, 228, 244);
    textSize(12.2f * uiS);
    text("Mode: " + getModeLabel(specimens[curSpec].mode), cx + 12.0f * uiS, cy + 48.0f * uiS);

    if (showZoneHint) {
      int pct = round(gapFrac * 100.0f);
      String partStr = is50Div ? ("~" + round(gapFrac * 10.0f) + "/10") : ("~" + round(gapFrac * 5.0f) + "/5");
      fill(135, 195, 255);
      textSize(11.2f * uiS);
      text("Gap: " + pct + "% (" + partStr + ") -> Zone " + zoneStartDiv + "-" + zoneEndDiv, cx + 12.0f * uiS, cy + 70.0f * uiS);
    } else {
      fill(175, 192, 214);
      textSize(11.4f * uiS);
      text("Inspect 3D / Loupe to read MSR & VSC", cx + 12.0f * uiS, cy + 70.0f * uiS);
    }

    fill(255, 200, 75);
    textSize(11.3f * uiS);
    text("Tap EYE GUIDE or REVEAL to verify!", cx + 12.0f * uiS, cy + 91.0f * uiS);
    fill(130, 195, 220);
    text("ZE = " + fmtSigned2(zeroError) + " mm  |  Trials: " + trials.size(), cx + 12.0f * uiS, cy + 110.0f * uiS);
  }
}

void drawMagnifiedLoupe(boolean blinkOn, float blinkWave) {
  int divCount = is50Div ? 50 : 25;
  float vsd = is50Div ? 0.98f : 0.48f;
  float msd = is50Div ? 1.00f : 0.50f;
  int eyeK  = constrain(round(eyeScanDiv), 0, divCount);

  fill(236, 240, 246, 248);
  stroke(showCoincidence ? (blinkOn ? color(255, 222, 0) : color(255, 65, 65)) : color(92, 118, 152));
  strokeWeight(showCoincidence ? 2.4f * uiS : 1.5f * uiS);
  rect(loupeX, loupeY, loupeW, loupeH, 10.0f * uiS);

  // Header bar
  fill(22, 30, 44);
  noStroke();
  rect(loupeX, loupeY, loupeW, 22.0f * uiS, 10.0f * uiS, 10.0f * uiS, 0, 0);
  fill(225, 236, 252);
  textAlign(LEFT, CENTER);
  textSize(10.0f * uiS);
  text("LOUPE  (" + (is50Div ? "50-DIV" : "25-DIV") + ")  |  Drag L<->R to scan eye", loupeX + 10.0f * uiS, loupeY + 11.0f * uiS);

  if (showCoincidence) {
    textAlign(RIGHT, CENTER);
    fill(blinkOn ? color(255, 234, 0) : color(255, 92, 92));
    text("VSC=" + vsc + " @ " + fmt2(coincideMainMm) + "mm", loupeX + loupeW - 10.0f * uiS, loupeY + 11.0f * uiS);
  } else if (autoEyeGuide) {
    // 4-step progress indicator dots in header
    float dotRight = loupeX + loupeW - 16.0f * uiS;
    for (int s = 3; s >= 0; s--) {
      boolean cur = (s == eyeGuideStep);
      fill(cur ? color(42, 255, 148) : (s < eyeGuideStep ? color(100, 195, 255) : color(75, 92, 118)));
      ellipse(dotRight - (3 - s) * 14.0f * uiS, loupeY + 11.0f * uiS, cur ? 8.5f * uiS : 5.5f * uiS, cur ? 8.5f * uiS : 5.5f * uiS);
    }
  } else if (showZoneHint) {
    textAlign(RIGHT, CENTER);
    fill(140, 195, 255);
    text("ZONE: " + zoneStartDiv + "-" + zoneEndDiv, loupeX + loupeW - 10.0f * uiS, loupeY + 11.0f * uiS);
  }

  // Scale horizontal mapping
  float vernierWidth = is50Div ? 49.0f : 12.0f;
  float leftMm  = floor(observedReading) - 2.5f;
  float rightMm = observedReading + vernierWidth + 2.5f;
  float spanMm  = max(14.0f, rightMm - leftMm);
  float padX    = 16.0f * uiS;
  float drawW   = loupeW - 2.0f * padX;
  float pxPerMm = drawW / spanMm;

  // Vertical bands inside loupe
  float eyeTrackTop = loupeY + 23.0f * uiS;
  float eyeTrackH   = 44.0f * uiS;
  float eyeY        = eyeTrackTop + eyeTrackH * 0.5f;
  float splitY      = loupeY + 118.0f * uiS;
  float botStripY   = loupeY + loupeH - 22.0f * uiS;

  // Eye track soft background rail
  fill(218, 226, 238);
  noStroke();
  rect(loupeX + 2.0f, eyeTrackTop, loupeW - 4.0f, eyeTrackH);
  stroke(180, 192, 210);
  strokeWeight(1.0f * uiS);
  line(loupeX + padX, eyeY, loupeX + loupeW - padX, eyeY);

  // Vernier lower panel background
  fill(226, 232, 240);
  noStroke();
  rect(loupeX + 2.0f, splitY, loupeW - 4.0f, botStripY - splitY);

  // --- 2-LINE CONCENTRATION ZONE & GAP HIGHLIGHT ---
  if (showZoneHint) {
    // A) Cyan gap band between the 2 Main Scale lines bracketing Vernier 0
    float gL = loupeX + padX + (gapLeftMm - leftMm) * pxPerMm;
    float gR = loupeX + padX + (gapRightMm - leftMm) * pxPerMm;
    float cgL = max(loupeX + 4.0f * uiS, gL);
    float cgR = min(loupeX + loupeW - 4.0f * uiS, gR);
    if (cgR > cgL) {
      fill(0, 210, 255, 85);
      noStroke();
      rect(cgL, eyeTrackTop + eyeTrackH + 1.0f, cgR - cgL, splitY - (eyeTrackTop + eyeTrackH) - 1.0f);
    }

    // B) Blue/indigo 5-division concentration zone block across BOTH scales
    float zStartMm = observedReading + zoneStartDiv * vsd;
    float zEndMm   = observedReading + zoneEndDiv * vsd;
    float zL = max(loupeX + 4.0f * uiS, loupeX + padX + (zStartMm - leftMm) * pxPerMm);
    float zR = min(loupeX + loupeW - 4.0f * uiS, loupeX + padX + (zEndMm - leftMm) * pxPerMm);
    if (zR > zL) {
      float zAlpha = (eyeGuideStep == 1) ? (85.0f + 55.0f * blinkWave) : 52.0f;
      fill(78, 128, 255, zAlpha);
      noStroke();
      rect(zL, eyeTrackTop + eyeTrackH + 1.0f, zR - zL, botStripY - (eyeTrackTop + eyeTrackH) - 2.0f);
      stroke(65, 108, 225, 170);
      strokeWeight(1.2f * uiS);
      line(zL, eyeTrackTop + eyeTrackH + 1.0f, zL, botStripY - 1.0f);
      line(zR, eyeTrackTop + eyeTrackH + 1.0f, zR, botStripY - 1.0f);
    }
  }

  // Exact blinking coincidence beam
  if (showCoincidence) {
    float cx = loupeX + padX + (coincideMainMm - leftMm) * pxPerMm;
    float a = 80.0f + 125.0f * blinkWave;
    noStroke();
    fill(blinkOn ? color(255, 224, 0, a) : color(255, 58, 58, a));
    rect(constrain(cx - 5.5f * uiS, loupeX + 4.0f * uiS, loupeX + loupeW - 15.0f * uiS), eyeTrackTop + eyeTrackH, 11.0f * uiS, botStripY - (eyeTrackTop + eyeTrackH), 3.0f * uiS);
  }

  // Split divider line between Main Scale & Vernier Scale
  stroke(50, 60, 74);
  strokeWeight(1.4f * uiS);
  line(loupeX + 4.0f, splitY, loupeX + loupeW - 4.0f, splitY);

  // --- MAIN SCALE TICKS ---
  int mStart = max(0, (int)floor(leftMm / msd));
  int mEnd   = min(round(MAX_MAIN_MM / msd), (int)ceil(rightMm / msd));
  for (int i = mStart; i <= mEnd; i++) {
    float mm = i * msd;
    float tx = loupeX + padX + (mm - leftMm) * pxPerMm;
    if (tx < loupeX + 6.0f * uiS || tx > loupeX + loupeW - 6.0f * uiS) continue;

    boolean isCm = (abs(mm - round(mm / 10.0f) * 10.0f) < 0.01f);
    boolean isHalfCm = (!isCm && abs(mm - round(mm / 5.0f) * 5.0f) < 0.01f);
    boolean isWhole = (!isCm && !isHalfCm && abs(mm - round(mm)) < 0.01f);
    float th = (isCm ? 24.0f : (isHalfCm ? 18.0f : (isWhole ? 13.0f : 8.5f))) * uiS;

    boolean isCoin = (showCoincidence && abs(mm - coincideMainMm) < 0.02f);
    boolean isGapLine = (showZoneHint && (abs(mm - gapLeftMm) < 0.02f || abs(mm - gapRightMm) < 0.02f));
    boolean isMsr = (showCoincidence && msr >= 0.0f && abs(mm - msr) < 0.02f);

    if (isCoin) {
      stroke(blinkOn ? color(210, 145, 0) : color(220, 20, 20));
      strokeWeight(3.0f * uiS);
    } else if (isMsr || isGapLine) {
      stroke(0, 155, 215);
      strokeWeight(2.3f * uiS);
    } else {
      stroke(28, 34, 44);
      strokeWeight((isCm ? 1.6f : 1.0f) * uiS);
    }
    line(tx, splitY - th, tx, splitY);

    if (isCm || (isHalfCm && pxPerMm > 11.0f * uiS)) {
      fill(20, 28, 40);
      noStroke();
      textAlign(CENTER, BOTTOM);
      textSize(9.2f * uiS);
      text(isCm ? str(round(mm / 10.0f)) : fmt0(mm), tx, splitY - th - 2.0f * uiS);
    }
  }

  // --- VERNIER SCALE TICKS & 2-LINE BRACKET HIGHLIGHT ---
  int leftB  = max(0, eyeK - 1);
  int rightB = min(divCount, eyeK + 1);
  boolean showBrackets = showZoneHint && (showEyes || autoEyeGuide);

  for (int k = 0; k <= divCount; k++) {
    float mm = observedReading + k * vsd;
    float tx = loupeX + padX + (mm - leftMm) * pxPerMm;
    if (tx < loupeX + 6.0f * uiS || tx > loupeX + loupeW - 6.0f * uiS) continue;

    boolean isMajor = (k % 5 == 0);
    boolean isLbl   = is50Div ? (k % 10 == 0) : (k % 5 == 0);
    float th = (isMajor ? 22.0f : 13.0f) * uiS;

    boolean isCoin    = (showCoincidence && k == vsc);
    boolean isZero    = (showCoincidence && k == 0);
    boolean isBracket = (showBrackets && (k == leftB || k == rightB) && k != eyeK);

    if (isCoin) {
      stroke(blinkOn ? color(210, 145, 0) : color(220, 20, 20));
      strokeWeight(3.0f * uiS);
    } else if (isBracket) {
      stroke(230, 92, 22);
      strokeWeight(2.4f * uiS);
    } else if (isZero) {
      stroke(0, 160, 210);
      strokeWeight(2.4f * uiS);
    } else {
      stroke(24, 30, 42);
      strokeWeight((isMajor ? 1.5f : 1.0f) * uiS);
    }
    line(tx, splitY, tx, splitY + th);

    // Small inward arrow marker showing left/right bracket symmetry
    if (isBracket) {
      noStroke();
      fill(215, 76, 18);
      textAlign(CENTER, TOP);
      textSize(9.5f * uiS);
      text((k < eyeK) ? ">" : "<", tx, splitY + 23.0f * uiS);
    }

    if (isLbl) {
      noStroke();
      fill(isCoin ? (blinkOn ? color(175, 115, 0) : color(200, 15, 15)) : color(20, 28, 40));
      textAlign(CENTER, TOP);
      textSize(9.2f * uiS);
      text(str(is50Div ? (k / 5) : k), tx, splitY + th + (isBracket ? 12.0f : 2.5f) * uiS);
    }
  }

  // --- ANIMATED EYE, SIGHT RAY & PERPENDICULAR RIGHT-ANGLE SYMBOL ---
  float eyePx = constrain(loupeX + padX + (eyeViewMm - leftMm) * pxPerMm, loupeX + 26.0f * uiS, loupeX + loupeW - 26.0f * uiS);
  boolean exactLock = (eyeGuideStep == 3) || (!autoEyeGuide && eyeK == vsc && abs(eyeScanDiv - vsc) < 0.2f);
  int rayCol = exactLock ? color(18, 178, 92) : color(0, 152, 210);

  if (showEyes) {
    // Side-gaze rays to bracketing lines when 2-Line Zone is ON
    if (showZoneHint && (eyeGuideStep == 2 || !autoEyeGuide)) {
      float lxMm = observedReading + leftB * vsd;
      float rxMm = observedReading + rightB * vsd;
      float lPx  = constrain(loupeX + padX + (lxMm - leftMm) * pxPerMm, loupeX + 6.0f * uiS, loupeX + loupeW - 6.0f * uiS);
      float rPx  = constrain(loupeX + padX + (rxMm - leftMm) * pxPerMm, loupeX + 6.0f * uiS, loupeX + loupeW - 6.0f * uiS);
      stroke(230, 105, 25, 130);
      strokeWeight(1.1f * uiS);
      if (leftB != eyeK)  line(eyePx, eyeY + 8.0f * uiS, lPx, splitY);
      if (rightB != eyeK) line(eyePx, eyeY + 8.0f * uiS, rPx, splitY);
    }

    // Main vertical straight-down sight ray
    stroke(rayCol);
    strokeWeight(exactLock ? 2.2f * uiS : 1.5f * uiS);
    line(eyePx, eyeY + 8.0f * uiS, eyePx, splitY + 28.0f * uiS);

    // Drawn vector right-angle perpendicular symbol (no Unicode dependency)
    float rq = 6.5f * uiS;
    line(eyePx, splitY - rq, eyePx + rq, splitY - rq);
    line(eyePx + rq, splitY - rq, eyePx + rq, splitY);

    // Animated eye icon
    float blink = getEyeBlinkAmount();
    float lookX = (autoEyeGuide && eyeGuideStep == 2) ? sin(millis() * 0.008f) * 0.6f : 0.0f;
    drawEyeIcon2D(eyePx, eyeY, 34.0f * uiS, 19.0f * uiS, lookX, 0.35f, blink, rayCol);
  }

  // Live step / guidance caption pill inside the eye track
  if ((showEyes || autoEyeGuide) && eyeGuideCaption.length() > 0) {
    textSize(9.5f * uiS);
    float cw = min(loupeW * 0.62f, textWidth(eyeGuideCaption) + 14.0f * uiS);
    float cy = eyeY - 10.5f * uiS;
    float cx;
    if (eyePx < loupeX + loupeW * 0.50f) {
      cx = min(loupeX + loupeW - cw - 8.0f * uiS, max(eyePx + 24.0f * uiS, loupeX + loupeW * 0.44f));
    } else {
      cx = max(loupeX + 8.0f * uiS, min(eyePx - cw - 24.0f * uiS, loupeX + 12.0f * uiS));
    }
    fill(exactLock ? color(12, 92, 54, 232) : color(20, 30, 46, 224));
    stroke(exactLock ? color(42, 248, 148) : color(92, 136, 192));
    strokeWeight(1.0f * uiS);
    rect(cx, cy, cw, 21.0f * uiS, 5.0f * uiS);
    fill(244, 250, 255);
    textAlign(CENTER, CENTER);
    text(eyeGuideCaption, cx + cw * 0.5f, cy + 10.5f * uiS);
  }

  // --- BOTTOM LEGEND STRIP ---
  fill(22, 30, 44);
  noStroke();
  rect(loupeX + 2.0f, botStripY, loupeW - 4.0f, loupeY + loupeH - botStripY - 2.0f, 0, 0, 9.0f * uiS, 9.0f * uiS);

  textSize(9.2f * uiS);
  textAlign(LEFT, CENTER);
  if (showCoincidence) {
    fill(0, 215, 255);
    text("0 -> MSR=" + (msr < 0 ? "<0" : fmt2(msr)) + "  |  VSC=" + vsc, loupeX + 10.0f * uiS, botStripY + 10.5f * uiS);
  } else if (showZoneHint) {
    int pct = round(gapFrac * 100.0f);
    fill(135, 200, 255);
    text("Gap: " + pct + "% across [" + fmt2(gapLeftMm) + ".." + fmt2(gapRightMm) + "]  |  Zone " + zoneStartDiv + "-" + zoneEndDiv, loupeX + 10.0f * uiS, botStripY + 10.5f * uiS);
  } else {
    fill(180, 195, 215);
    text("Tip: Enable 2-LINE ZONE to narrow to 5 ticks", loupeX + 10.0f * uiS, botStripY + 10.5f * uiS);
  }

  textAlign(RIGHT, CENTER);
  if (showEyes) {
    fill(exactLock ? color(68, 248, 152) : color(255, 206, 110));
    text("EYE @ div " + eyeK + (showZoneHint ? "  [> < = 2-line bracket]" : ""), loupeX + loupeW - 10.0f * uiS, botStripY + 10.5f * uiS);
  }
}

void drawEyeIcon2D(float cx, float cy, float ew, float eh, float lookX, float lookY, float blink, int ringCol) {
  float hw = ew * 0.5f;
  float openF = max(0.08f, 1.0f - blink);
  float hh = eh * 0.5f * openF;

  // Soft outer halo ring
  noStroke();
  fill(red(ringCol), green(ringCol), blue(ringCol), 55);
  ellipse(cx, cy, ew + 10.0f * uiS, eh + 8.0f * uiS);

  // Sclera almond shape
  fill(248, 251, 255);
  stroke(26, 36, 52);
  strokeWeight(1.5f * uiS);
  beginShape();
  for (int i = 0; i <= 14; i++) {
    float f = i / 14.0f;
    vertex(cx + lerp(-hw, hw, f), cy - sin(f * PI) * hh);
  }
  for (int i = 14; i >= 0; i--) {
    float f = i / 14.0f;
    vertex(cx + lerp(-hw, hw, f), cy + sin(f * PI) * hh);
  }
  endShape(CLOSE);

  if (openF > 0.22f) {
    float ix = cx + lookX * ew * 0.12f;
    float iy = cy + lookY * eh * 0.10f;
    float irD = eh * 0.62f * min(1.0f, openF * 1.25f);

    noStroke();
    fill(ringCol);
    ellipse(ix, iy, irD, irD);

    fill(16, 22, 32);
    ellipse(ix, iy, irD * 0.50f, irD * 0.50f);

    fill(255);
    ellipse(ix + irD * 0.18f, iy - irD * 0.18f, irD * 0.22f, irD * 0.22f);
  }

  // Bold upper eyelid contour
  noFill();
  stroke(20, 28, 42);
  strokeWeight(2.0f * uiS);
  beginShape();
  for (int i = 0; i <= 14; i++) {
    float f = i / 14.0f;
    vertex(cx + lerp(-hw, hw, f), cy - sin(f * PI) * hh);
  }
  endShape();
}

void drawEyeSlider() {
  int divCount = is50Div ? 50 : 25;

  fill(28, 38, 56);
  stroke(showEyes ? color(68, 178, 225) : color(82, 98, 126));
  strokeWeight(1.2f * uiS);
  rect(eyeSliderX, eyeSliderY, eyeSliderW, eyeSliderH, 7.0f * uiS);

  // Highlight matching 5-div zone band inside slider track
  if (showZoneHint) {
    float zxL = eyeSliderX + (zoneStartDiv / (float)divCount) * eyeSliderW;
    float zxR = eyeSliderX + (zoneEndDiv / (float)divCount) * eyeSliderW;
    noStroke();
    fill(78, 128, 255, 130);
    rect(zxL, eyeSliderY + 3.0f * uiS, max(4.0f * uiS, zxR - zxL), eyeSliderH - 6.0f * uiS, 4.0f * uiS);
  }

  // Coincidence marker line inside slider when revealed
  if (showCoincidence) {
    float cx = eyeSliderX + (vsc / (float)divCount) * eyeSliderW;
    stroke(255, 228, 0);
    strokeWeight(2.4f * uiS);
    line(cx, eyeSliderY + 2.0f * uiS, cx, eyeSliderY + eyeSliderH - 2.0f * uiS);
  }

  // Eye thumb knob
  float frac = constrain(eyeScanDiv / (float)divCount, 0.0f, 1.0f);
  float thumbX = eyeSliderX + frac * eyeSliderW;
  fill(autoEyeGuide ? color(38, 232, 136) : color(0, 206, 255));
  stroke(255);
  strokeWeight(1.4f * uiS);
  rect(thumbX - 10.0f * uiS, eyeSliderY + 3.0f * uiS, 20.0f * uiS, eyeSliderH - 6.0f * uiS, 5.0f * uiS);

  noStroke();
  fill(232, 242, 255, 215);
  textAlign(CENTER, CENTER);
  textSize(10.0f * uiS);
  int eyeK = constrain(round(eyeScanDiv), 0, divCount);
  String info = autoEyeGuide
    ? "AUTO EYE GUIDE RUNNING  (tap slider to take control)"
    : "EYE SCAN  L <-> R   |   div " + eyeK + " / " + divCount;
  text(info, eyeSliderX + eyeSliderW * 0.5f, eyeSliderY + eyeSliderH * 0.5f);
}

void drawJawSlider() {
  fill(32, 42, 58);
  stroke(88, 106, 134);
  strokeWeight(1.2f * uiS);
  rect(sliderX, sliderY, sliderW, sliderH, 8.0f * uiS);

  Specimen sp = specimens[curSpec];
  if (sp.mode == MODE_OUTSIDE) {
    float stopX = sliderX + (sp.size / MAX_OPENING) * sliderW;
    fill(20, 118, 72, 130);
    noStroke();
    rect(sliderX + 2.0f, sliderY + 2.0f, max(0.0f, stopX - sliderX - 2.0f), sliderH - 4.0f, 6.0f * uiS, 0, 0, 6.0f * uiS);
    stroke(46, 250, 148);
    strokeWeight(2.5f * uiS);
    line(stopX, sliderY + 2.0f, stopX, sliderY + sliderH - 2.0f);
  } else if (sp.mode == MODE_INSIDE || sp.mode == MODE_DEPTH) {
    float stopX = sliderX + (sp.size / MAX_OPENING) * sliderW;
    fill(20, 118, 72, 130);
    noStroke();
    rect(stopX, sliderY + 2.0f, max(0.0f, sliderX + sliderW - stopX - 2.0f), sliderH - 4.0f, 0, 6.0f * uiS, 6.0f * uiS, 0);
    stroke(46, 250, 148);
    strokeWeight(2.5f * uiS);
    line(stopX, sliderY + 2.0f, stopX, sliderY + sliderH - 2.0f);
  }

  float thumbX = sliderX + (jawOpening / MAX_OPENING) * sliderW;
  fill(isLocked ? color(220, 100, 60) : (isTouching ? color(40, 238, 136) : color(0, 198, 255)));
  stroke(255);
  strokeWeight(1.5f * uiS);
  rect(thumbX - 10.0f * uiS, sliderY + 3.0f * uiS, 20.0f * uiS, sliderH - 6.0f * uiS, 6.0f * uiS);

  noStroke();
  fill(228, 238, 252, 200);
  textAlign(CENTER, CENTER);
  textSize(10.2f * uiS);
  String info = isTouching
    ? "CONTACT AT " + fmt2(jawOpening) + " mm (HARD STOP)"
    : "SLIDE JAW  |  Fine Adj: -0.02 / +0.02";
  text(info, sliderX + sliderW * 0.5f, sliderY + sliderH * 0.5f);
}

void drawPartCalloutsOverlay() {
  for (int i = 0; i < 9; i++) {
    if (!calloutShow[i]) continue;
    float sx = calloutSX[i];
    float sy = calloutSY[i];
    if (sx < 10 || sx > width - 10 || sy < 56 * uiS || sy > height - 150 * uiS) continue;

    float offY = (i == 2 || i == 3 || i == 4 || i == 7) ? -34.0f * uiS : 32.0f * uiS;
    float lx = constrain(sx, 70.0f * uiS, width - 70.0f * uiS);
    float ly = constrain(sy + offY, 72.0f * uiS, height - 162.0f * uiS);

    stroke(0, 224, 255, 210);
    strokeWeight(1.4f * uiS);
    line(sx, sy, lx, ly);
    noStroke();
    fill(0, 224, 255);
    ellipse(sx, sy, 6.0f * uiS, 6.0f * uiS);

    textSize(10.2f * uiS);
    float tw = textWidth(calloutLabels[i]) + 14.0f * uiS;
    fill(14, 22, 34, 225);
    stroke(0, 210, 240, 175);
    strokeWeight(1.0f * uiS);
    rect(lx - tw * 0.5f, ly - 11.0f * uiS, tw, 22.0f * uiS, 5.0f * uiS);
    fill(242, 250, 255);
    textAlign(CENTER, CENTER);
    text(calloutLabels[i], lx, ly);
  }
}

// ============================================================================
// EX. NO. 1 TABULATION MODAL OVERLAY
// ============================================================================
void drawTableModal() {
  fill(0, 0, 0, 175);
  noStroke();
  rect(0, 0, width, height);

  float mw = width * 0.92f;
  float mh = height * 0.86f;
  float mx = (width - mw) * 0.5f;
  float my = (height - mh) * 0.5f;

  fill(20, 26, 38, 250);
  stroke(88, 120, 168);
  strokeWeight(1.8f * uiS);
  rect(mx, my, mw, mh, 12.0f * uiS);

  fill(238, 245, 255);
  textAlign(LEFT, CENTER);
  textSize(15.0f * uiS);
  text("EX. NO. 1 TABULATION  |  LC = 0.02 mm  |  ZERO ERROR = " + fmtSigned2(zeroError) + " mm", mx + 18.0f * uiS, my + 30.0f * uiS);

  drawBtn(btnModalFill,  color(34, 134, 108));
  drawBtn(btnModalClear, color(168, 72, 58));
  drawBtn(btnModalClose, color(72, 92, 128));

  float ty = my + 60.0f * uiS;
  float rowH = 26.0f * uiS;
  float[] cols = { 0.045f, 0.185f, 0.06f, 0.09f, 0.07f, 0.09f, 0.095f, 0.075f, 0.105f, 0.095f, 0.09f };
  String[] hdrs = { "Sl", "Specimen / Dim", "Trial", "MSR", "VSC", "VSR", "Obs TR", "ZE", "True V1", "Dig V2", "|V1-V2|" };

  float tx = mx + 14.0f * uiS;
  float tw = mw - 28.0f * uiS;
  fill(36, 48, 68);
  noStroke();
  rect(tx, ty, tw, rowH + 4.0f * uiS, 4.0f * uiS);

  float cx = tx;
  fill(170, 224, 255);
  textAlign(CENTER, CENTER);
  textSize(10.5f * uiS);
  for (int i = 0; i < hdrs.length; i++) {
    float cw = tw * cols[i];
    text(hdrs[i], cx + cw * 0.5f, ty + (rowH + 4.0f * uiS) * 0.5f);
    cx += cw;
  }

  int maxRows = max(1, (int)((mh - 190.0f * uiS) / rowH));
  int startIdx = max(0, trials.size() - maxRows);
  float ry = ty + rowH + 6.0f * uiS;

  if (trials.size() == 0) {
    fill(175, 190, 212);
    textAlign(CENTER, CENTER);
    textSize(13.0f * uiS);
    text("No trials logged yet. Touch an object and tap LOG TRIAL, or tap FILL SAMPLES above.", mx + mw * 0.5f, ry + 56.0f * uiS);
  } else {
    for (int r = startIdx; r < trials.size(); r++) {
      TrialEntry tr = trials.get(r);
      fill((r % 2 == 0) ? color(26, 34, 48) : color(32, 42, 58));
      noStroke();
      rect(tx, ry, tw, rowH - 1.0f);

      String[] vals = {
        str(r + 1), tr.specName, str(tr.trialNo),
        fmt2(tr.msrVal), str(tr.vscVal), fmt2(tr.vsrVal),
        fmt2(tr.obsVal), fmtSigned2(tr.zeVal),
        fmt2(tr.trueVal), fmt2(tr.digVal), fmt2(tr.devVal)
      };
      cx = tx;
      textSize(10.2f * uiS);
      for (int i = 0; i < vals.length; i++) {
        float cw = tw * cols[i];
        fill(i == 8 ? color(255, 228, 86) : (i == 10 ? color(68, 240, 148) : color(232, 240, 250)));
        text(vals[i], cx + cw * 0.5f, ry + rowH * 0.48f);
        cx += cw;
      }
      ry += rowH;
    }
  }

  String curName = specimens[curSpec].shortName;
  int count = 0;
  float sumTrue = 0.0f;
  for (int i = 0; i < trials.size(); i++) {
    if (trials.get(i).specName.equals(curName)) {
      sumTrue += trials.get(i).trueVal;
      count++;
    }
  }
  String avgStr = (count > 0) ? "     |     Avg (" + curName + ", n=" + count + ") = " + fmt2(sumTrue / count) + " mm" : "";

  float fy = my + mh - 92.0f * uiS;
  fill(28, 38, 56);
  stroke(76, 102, 138);
  strokeWeight(1.1f * uiS);
  rect(tx, fy, tw, 76.0f * uiS, 8.0f * uiS);
  noStroke();
  textAlign(LEFT, CENTER);
  fill(0, 224, 255);
  textSize(11.5f * uiS);
  text("MODEL CALCULATION  (Current Position - " + specimens[curSpec].name + ")" + avgStr, tx + 14.0f * uiS, fy + 19.0f * uiS);
  fill(236, 242, 252);
  text("MSR = " + fmt2(msr) + " mm     |     VSC = " + vsc + " div     |     VSR = " + vsc + " x 0.02 = " + fmt2(vsr) + " mm", tx + 14.0f * uiS, fy + 40.0f * uiS);
  fill(255, 228, 92);
  text("Obs TR = " + fmt2(observedReading) + " mm     |     ZE = " + fmtSigned2(zeroError) + " mm     |     Correct TR = Obs - (ZE) = " + fmt2(correctedReading) + " mm", tx + 14.0f * uiS, fy + 60.0f * uiS);
}

void logCurrentTrial() {
  Specimen sp = specimens[curSpec];
  int tn = 1;
  for (int i = 0; i < trials.size(); i++) {
    if (trials.get(i).specName.equals(sp.shortName)) tn++;
  }
  trials.add(new TrialEntry(sp.shortName, tn, msr, vsc, vsr, observedReading, zeroError, correctedReading, sp.digitalVal));
  showToast("Logged " + sp.shortName + " (Trial " + tn + "): " + fmt2(correctedReading) + " mm");
}

void fillSampleTrials() {
  trials.clear();
  int divCount = is50Div ? 50 : 25;
  float msdVal = is50Div ? 1.0f : 0.5f;
  for (int i = 1; i < specimens.length; i++) {
    Specimen sp = specimens[i];
    int steps = round(sp.size / LC);
    int msdU = steps / divCount;
    int sc = steps % divCount;
    float m = msdU * msdVal;
    float vr = sc * LC;
    trials.add(new TrialEntry(sp.shortName, 1, m, sc, vr, sp.size, 0.00f, sp.size, sp.digitalVal));
  }
  showToast("Loaded all 8 Ex. No. 1 sample readings!");
}

// ============================================================================
// TOUCH / INPUT HANDLING (APDE compatible)
// ============================================================================
void updateEyeFromLoupeX(float mx) {
  float vsd = is50Div ? 0.98f : 0.48f;
  float vernierWidth = is50Div ? 49.0f : 12.0f;
  float leftMm  = floor(observedReading) - 2.5f;
  float rightMm = observedReading + vernierWidth + 2.5f;
  float spanMm  = max(14.0f, rightMm - leftMm);
  float padX    = 16.0f * uiS;
  float drawW   = loupeW - 2.0f * padX;
  float frac    = constrain((mx - (loupeX + padX)) / drawW, 0.0f, 1.0f);
  float mm      = leftMm + frac * spanMm;
  int   divCount = is50Div ? 50 : 25;
  eyeScanDiv = constrain((mm - observedReading) / vsd, 0.0f, (float)divCount);
}

void mousePressed() {
  touchConsumedUI   = false;
  draggingSlider    = false;
  draggingEyeSlider = false;
  draggingEyeLoupe  = false;

  if (showTable) {
    touchConsumedUI = true;
    if (btnModalClose.hit(mouseX, mouseY)) showTable = false;
    else if (btnModalClear.hit(mouseX, mouseY)) { trials.clear(); showToast("Tabulation cleared"); }
    else if (btnModalFill.hit(mouseX, mouseY)) fillSampleTrials();
    return;
  }

  // --- TOP BAR ---
  if (btnScaleType.hit(mouseX, mouseY)) {
    is50Div = !is50Div;
    computeReadings();
    showToast(is50Div ? "Switched to 50-Div (1mm MSD, 0.02mm LC)" : "Switched to 25-Div (0.5mm MSD, 0.02mm LC)");
    touchConsumedUI = true; return;
  }
  if (btnPrevObj.hit(mouseX, mouseY)) { selectSpecimen(curSpec - 1); touchConsumedUI = true; return; }
  if (btnNextObj.hit(mouseX, mouseY) || btnObjDisp.hit(mouseX, mouseY)) { selectSpecimen(curSpec + 1); touchConsumedUI = true; return; }
  if (btnZE.hit(mouseX, mouseY)) {
    if (abs(zeroError) < 0.001f) zeroError = 0.06f;
    else if (zeroError > 0.0f)   zeroError = -0.04f;
    else                         zeroError = 0.00f;
    computeReadings();
    showToast("Zero Error set to " + fmtSigned2(zeroError) + " mm");
    touchConsumedUI = true; return;
  }
  if (btnParts.hit(mouseX, mouseY)) { showParts = !showParts; touchConsumedUI = true; return; }
  if (btnTable.hit(mouseX, mouseY)) { showTable = true; touchConsumedUI = true; return; }

  // --- ROW 0: EYE SCAN SLIDER & 2-LINE TOGGLES ---
  int divCount = is50Div ? 50 : 25;
  if (btnEyeLeft.hit(mouseX, mouseY)) {
    autoEyeGuide = false;
    showEyes = true;
    eyeScanDiv = constrain(round(eyeScanDiv) - 1, 0.0f, (float)divCount);
    touchConsumedUI = true; return;
  }
  if (btnEyeRight.hit(mouseX, mouseY)) {
    autoEyeGuide = false;
    showEyes = true;
    eyeScanDiv = constrain(round(eyeScanDiv) + 1, 0.0f, (float)divCount);
    touchConsumedUI = true; return;
  }
  if (mouseX >= eyeSliderX && mouseX <= eyeSliderX + eyeSliderW && mouseY >= eyeSliderY && mouseY <= eyeSliderY + eyeSliderH) {
    draggingEyeSlider = true;
    touchConsumedUI = true;
    autoEyeGuide = false;
    showEyes = true;
    float frac = constrain((mouseX - eyeSliderX) / eyeSliderW, 0.0f, 1.0f);
    eyeScanDiv = frac * divCount;
    return;
  }
  if (btnEyes.hit(mouseX, mouseY)) {
    showEyes = !showEyes;
    if (!showEyes) autoEyeGuide = false;
    showToast(showEyes ? "Animated Observer Eye ON (2D & 3D)" : "Observer Eye hidden");
    touchConsumedUI = true; return;
  }
  if (btnZoneHint.hit(mouseX, mouseY)) {
    showZoneHint = !showZoneHint;
    showToast(showZoneHint ? "2-Line Zone & Bracket Check ON" : "2-Line Zone hidden (free reading)");
    touchConsumedUI = true; return;
  }
  if (btnEyeGuide.hit(mouseX, mouseY)) {
    autoEyeGuide = !autoEyeGuide;
    if (autoEyeGuide) {
      showEyes = true;
      showZoneHint = true;
      showLoupe = true;
      eyeGuideStartMs = millis();
      showToast("EYE GUIDE: Watch 4-step movement (Gap -> Zone -> 2-Lines -> Lock)");
    } else {
      showToast("EYE GUIDE paused - drag slider manually");
    }
    touchConsumedUI = true; return;
  }

  // --- ROW 1: JAW SLIDER & FINE STEPS ---
  if (btnStepM1.hit(mouseX, mouseY))  { autoClosing = false; applyJawOpening(jawOpening - 1.0f); touchConsumedUI = true; return; }
  if (btnStepM02.hit(mouseX, mouseY)) { autoClosing = false; applyJawOpening(jawOpening - 0.02f); touchConsumedUI = true; return; }
  if (btnStepP02.hit(mouseX, mouseY)) { autoClosing = false; applyJawOpening(jawOpening + 0.02f); touchConsumedUI = true; return; }
  if (btnStepP1.hit(mouseX, mouseY))  { autoClosing = false; applyJawOpening(jawOpening + 1.0f); touchConsumedUI = true; return; }

  if (mouseX >= sliderX && mouseX <= sliderX + sliderW && mouseY >= sliderY && mouseY <= sliderY + sliderH) {
    draggingSlider = true;
    touchConsumedUI = true;
    autoClosing = false;
    float frac = constrain((mouseX - sliderX) / sliderW, 0.0f, 1.0f);
    applyJawOpening(frac * MAX_OPENING);
    return;
  }

  // --- ROW 2: PRIMARY BUTTONS ---
  if (btnReveal.hit(mouseX, mouseY)) {
    showCoincidence = !showCoincidence;
    showToast(showCoincidence ? "Blinking coincidence revealed!" : "Coincidence hidden (practice mode)");
    touchConsumedUI = true; return;
  }
  if (btnAutoTouch.hit(mouseX, mouseY)) {
    if (isLocked) showToast("JAW LOCKED! Tap LOCK to unlock");
    else if (isTouching) showToast("Already touching object at " + fmt2(jawOpening) + " mm!");
    else autoClosing = !autoClosing;
    touchConsumedUI = true; return;
  }
  if (btnLock.hit(mouseX, mouseY)) {
    isLocked = !isLocked;
    if (isLocked) autoClosing = false;
    showToast(isLocked ? "Locking screw tightened!" : "Locking screw loosened");
    touchConsumedUI = true; return;
  }
  if (btnLoupe.hit(mouseX, mouseY))    { showLoupe = !showLoupe; touchConsumedUI = true; return; }
  if (btnDragMode.hit(mouseX, mouseY)) { dragModeJaw = !dragModeJaw; showToast(dragModeJaw ? "Touch caliper to slide jaw" : "Touch caliper to orbit 3D"); touchConsumedUI = true; return; }
  if (btnZoomOut.hit(mouseX, mouseY))  { camLerping = false; camDist = min(260.0f, camDist + 22.0f); touchConsumedUI = true; return; }
  if (btnZoomIn.hit(mouseX, mouseY))   { camLerping = false; camDist = max(34.0f, camDist - 22.0f); touchConsumedUI = true; return; }
  if (btnScaleCam.hit(mouseX, mouseY)) {
    float cx = SCALE_ORIGIN_X + jawOpening + (is50Div ? 20.0f : 8.0f);
    setCamTarget(0.0f, -0.02f, is50Div ? 82.0f : 56.0f, cx, 11.5f, 2.0f);
    touchConsumedUI = true; return;
  }
  if (btnResetCam.hit(mouseX, mouseY)) {
    if (specimens[curSpec].mode == MODE_DEPTH) setCamTarget(-0.18f, -0.16f, 134.0f, 156.0f, 4.0f, 0.0f);
    else if (specimens[curSpec].mode == MODE_INSIDE) setCamTarget(-0.08f, -0.06f, 158.0f, 38.0f, -15.0f, 0.0f);
    else setCamTarget(-0.10f, -0.10f, 152.0f, 68.0f, (curSpec == 5 || curSpec == 7) ? 16.0f : 11.0f, 0.0f);
    touchConsumedUI = true; return;
  }
  if (btnLogTrial.hit(mouseX, mouseY)) { logCurrentTrial(); touchConsumedUI = true; return; }

  // Direct L<->R eye dragging inside the 2D Magnified Loupe
  if (showLoupe && mouseX >= loupeX && mouseX <= loupeX + loupeW && mouseY >= loupeY && mouseY <= loupeY + loupeH) {
    draggingEyeLoupe = true;
    autoEyeGuide = false;
    showEyes = true;
    touchConsumedUI = true;
    updateEyeFromLoupeX(mouseX);
    return;
  }

  // Block 3D drag inside top/bottom docks
  if (mouseY < 56.0f * uiS || mouseY > height - 150.0f * uiS) {
    touchConsumedUI = true; return;
  }
}

void mouseDragged() {
  if (showTable) return;
  if (draggingEyeSlider) {
    int divCount = is50Div ? 50 : 25;
    float frac = constrain((mouseX - eyeSliderX) / eyeSliderW, 0.0f, 1.0f);
    eyeScanDiv = frac * divCount;
    return;
  }
  if (draggingEyeLoupe) {
    updateEyeFromLoupeX(mouseX);
    return;
  }
  if (draggingSlider) {
    float frac = constrain((mouseX - sliderX) / sliderW, 0.0f, 1.0f);
    applyJawOpening(frac * MAX_OPENING);
    return;
  }
  if (touchConsumedUI) return;

  float dx = mouseX - pmouseX;
  float dy = mouseY - pmouseY;

  if (dragModeJaw) {
    autoClosing = false;
    float mmPerPx = (camDist * 1.15f) / max(320.0f, width * 0.72f);
    if (cos(camYaw) < 0.0f) mmPerPx = -mmPerPx;
    applyJawOpening(jawOpening + dx * mmPerPx);
  } else {
    camLerping = false;
    camYaw -= dx * 0.0065f;
    camPitch = constrain(camPitch + dy * 0.0055f, -1.15f, 1.15f);
  }
}

void mouseReleased() {
  draggingSlider    = false;
  draggingEyeSlider = false;
  draggingEyeLoupe  = false;
  touchConsumedUI   = false;
}

// ============================================================================
// UTILITY HELPERS
// ============================================================================
void showToast(String msg) {
  toastMsg = msg;
  toastUntil = millis() + 2600;
}

String fmt2(float v) {
  if (abs(v) < 0.0005f) return "0.00";
  return (v < 0.0f ? "-" : "") + nf(abs(v), 1, 2);
}

String fmtSigned2(float v) {
  if (abs(v) < 0.0005f) return "0.00";
  return (v > 0.0f ? "+" : "-") + nf(abs(v), 1, 2);
}

String fmt0(float v) {
  return str(round(v));
}

String getModeLabel(int m) {
  if (m == MODE_OUTSIDE) return "Outside (Lower Jaws)";
  if (m == MODE_INSIDE)  return "Inside (Knife-Edge Jaws)";
  if (m == MODE_DEPTH)   return "Depth (Depth Blade)";
  return "Free Slide (Zero Check)";
}
