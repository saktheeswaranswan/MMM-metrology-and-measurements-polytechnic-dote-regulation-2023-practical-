// ============================================================================
// SINE BAR 3D METROLOGY LAB SIMULATION - APDE (Android Processing P3D)
// Features:
//  - Standard Sine Bars: 100, 200, 250, 300 mm (4 true 3D relief holes)
//  - Exact Roller Center Math: sin(theta) = h / L (zero gaps / zero clipping)
//  - Open 3D Wooden Slip Gauge Box (24 wringable blocks: 0.01 mm to 100 mm)
//  - Exact Slip Gauge Combination Readout + Gold Guide Highlights (0.00 mm err)
//  - Smart AUTO TUNE Button: un-wrings wrong/excess blocks & wrings exact set
//  - Live Angle Arc at left roller + Angle readouts across Panel / Tray / Dial
//  - Tap blocks directly in the 3D box OR on the bottom tray to fly & wring
//  - Tapered Component (Red hover -> Blue seated) aligned to sine bar normal
//  - Animated 3D Dial Indicator + Surface Gauge Stand + Magnified Dial Inset
//  - Full AUTO DEMO showing trial height deflection -> correction -> 0.00 mm
// ============================================================================

// -------------------- CONSTANTS & STATE --------------------
final int STAGE_OVERVIEW  = 0;
final int STAGE_SLIPBOX   = 1;
final int STAGE_COMPONENT = 2;
final int STAGE_DIAL      = 3;

final int[] BAR_SIZES     = { 100, 200, 250, 300 };
final float[] COMP_ANGLES = { 15.0f, 20.0f, 25.0f, 30.0f };

// Complete 24-block metric set (covers every .01 mm increment cleanly!)
final float[] GAUGE_SIZES = {
  100.0f, 75.0f, 50.0f, 30.0f, 25.0f, 20.0f, 15.0f, 10.0f,
  5.0f,   4.0f,  3.0f,  2.0f,  1.5f,  1.0f,  0.5f,  0.4f,
  0.3f,   0.2f,  0.1f,  0.05f, 0.04f, 0.03f, 0.02f, 0.01f
};
final String[] GAUGE_LABELS = {
  "100", "75",  "50",  "30",  "25",   "20",   "15",   "10",
  "5",   "4",   "3",   "2",   "1.5",  "1",    "0.5",  "0.4",
  "0.3", "0.2", "0.1", "0.05","0.04", "0.03", "0.02", "0.01"
};

// Geometric dimensions (mm, Processing +Y is DOWN, surface plate top Y = 0)
final float ROLLER_R   = 12.0f;
final float BAR_TOP    = -34.0f;
final float BAR_BOT    = -8.0f;
final float BAR_HALF_D = 16.0f;
final float PLATE_W    = 390.0f;
final float PLATE_D    = 136.0f;
final float PLATE_H    = 36.0f;

// Wooden Slip Gauge Box (3 rows x 8 cols right beside surface plate)
final float BOX_CX    = 314.0f;
final float BOX_CZ    = 0.0f;
final float BOX_W     = 198.0f;
final float BOX_D     = 144.0f;
final float BOX_H     = 28.0f;
final float BOX_FLOOR = -12.0f;

int stage = STAGE_OVERVIEW;
int barSizeIdx = 1;      // Default: 200 mm
int compAngleIdx = 3;    // Default: 30.0 deg (h_req = 100.00 mm)

float barL = 200.0f;
float targetAngleDeg = 30.0f;
float curH = 0.0f;       // Smoothly animated effective stack height (mm)
float rollerLift = 0.0f; // Extra clearance lift while sliding a block underneath

// Component animation
boolean compPlaced = false;
float compAnim = 0.0f;   // 0 = hovering red, 1 = seated blue

// Dial gauge sweep animation
boolean dialSweeping = true;
float dialU = 0.08f;     // 0.08 (left) -> 0.92 (right)
int dialDir = 1;
float refSurfaceY = 0.0f;
float lastDialDisp = 0.0f;
float dialHeadScreenX = 0, dialHeadScreenY = 0;

// Visual flash on wringing
float wringFlash = 0.0f;
float wringFlashY = 0.0f;
float wringFlashX = 0.0f;

// Slip gauges & animations
ArrayList<GaugeBlock> blocks = new ArrayList<GaugeBlock>();
ArrayList<Integer> stackIndices = new ArrayList<Integer>();
ArrayList<PendingOp> pendingOps = new ArrayList<PendingOp>();
FlyingGauge activeFly = null;

// Precomputed exact recommended slip gauge combination
ArrayList<Integer> targetCombo = new ArrayList<Integer>();
boolean[] inTargetCombo = new boolean[GAUGE_SIZES.length];
float targetComboSum = 0.0f;
float targetComboAngleDeg = 0.0f;
String comboShortStr = "";

// Auto-tune & Auto-demo states
boolean autoTuning = false;
boolean autoDemo = false;
int demoPhase = 0;
float demoTimer = 0.0f;
int demoHeldIdx = -1;
String statusBanner = "Tap slip gauges, press AUTO TUNE for exact 0.00 mm, or run AUTO DEMO";

// Camera controls (orbit angles; negative pitch looks down from above)
float curYaw = 0.26f, curPitch = -0.32f, curDist = 560.0f;
float targetYaw = 0.26f, targetPitch = -0.32f, targetDist = 560.0f;
float curTargetX = 66.0f, curTargetY = -62.0f, curTargetZ = 0.0f;
float tgtTargetX = 66.0f, tgtTargetY = -62.0f, tgtTargetZ = 0.0f;

// Projected 2D screen anchor coordinates (updated during 3D render pass)
float[] scLeftRoller   = new float[2];
float[] scRightRoller  = new float[2];
float[] scRollerRimL   = new float[2];
float[] scRollerRimR   = new float[2];
float[] scStackTop     = new float[2];
float[] scStackBot     = new float[2];
float[] scPlateLabel   = new float[2];
float[] scCompLabel    = new float[2];
float[] scCompTopL     = new float[2];
float[] scCompTopR     = new float[2];
float[] scCompTopCur   = new float[2];
float[] scRefLineL     = new float[2];
float[] scRefLineR     = new float[2];
float[] scPlateLineL   = new float[2];
float[] scPlateLineR   = new float[2];
float[] scTriA         = new float[2];
float[] scTriB         = new float[2];
float[] scTriC         = new float[2];
float[] scBoxTitle     = new float[2];
float[] scArcH         = new float[2];
float[][] scArcPts     = new float[17][2];

// Layout metrics (recomputed dynamically on screen resize)
float lastW = -1, lastH = -1;
float uiS = 1.0f;
float topBarH = 56.0f;
float trayH = 98.0f;
float panelX = 10, panelY = 64, panelW = 272, panelH = 358;

// UI Buttons (stored as float[]{x, y, w, h})
float[][] stageBtns   = new float[4][4];
float[]   demoBtn     = new float[4];
float[][] sizeBtns    = new float[4][4];
float[][] angleBtns   = new float[4][4];
float[]   autoTuneBtn = new float[4];
float[]   undoBtn     = new float[4];
float[]   clearBtn    = new float[4];
float[]   camIsoBtn   = new float[4];
float[]   camFrontBtn = new float[4];
float[]   camPlusBtn  = new float[4];
float[]   camMinusBtn = new float[4];
float[]   camResetBtn = new float[4];

// Touch / drag state
float downX, downY, prevMX, prevMY, dragDist;
boolean downOnUI = false;
int lastMillis = 0;

// -------------------- DATA CLASSES --------------------
class GaugeBlock {
  int idx;
  float thick;
  String lbl;
  int row, col;
  boolean used;
  boolean flying;
  float boxX, boxY, boxZ;   // Center of block inside wooden box
  float dispH;              // Visual height inside wooden box
  float scX, scY;           // Projected 2D center in 3D view
  float scStackX, scStackY; // Projected 2D center if currently on top of stack
  float btnX, btnY, btnW, btnH;

  GaugeBlock(int idx, float thick, String lbl, int row, int col) {
    this.idx = idx;
    this.thick = thick;
    this.lbl = lbl;
    this.row = row;
    this.col = col;
    this.used = false;
    this.flying = false;
    // 3 rows x 8 cols neatly inside wooden box
    this.boxX = BOX_CX + (col - 3.5f) * 22.0f;
    this.boxZ = BOX_CZ + (row - 1) * 39.0f;
    // Visual stepped height inside tray (large blocks taller, thin foils compact)
    this.dispH = constrain(map(sqrt(thick), 0.1f, 10.0f, 6.0f, 34.0f), 6.0f, 34.0f);
    this.boxY = BOX_FLOOR - this.dispH * 0.5f;
  }
}

class PendingOp {
  int blockIdx;
  boolean removing;
  PendingOp(int blockIdx, boolean removing) {
    this.blockIdx = blockIdx;
    this.removing = removing;
  }
}

class FlyingGauge {
  int blockIdx;
  boolean removing;
  float t;
  float duration;
  float startX, startY, startZ;
  float stageX, stageY, stageZ;
  float endX, endY, endZ;
  float curX, curY, curZ;
  float rotY;
  float baseStackH;

  FlyingGauge(int blockIdx, boolean removing, boolean fastMode) {
    this.blockIdx = blockIdx;
    this.removing = removing;
    this.t = 0.0f;
    if (fastMode) {
      this.duration = removing ? 0.56f : 0.68f;
    } else {
      this.duration = removing ? 0.90f : 1.10f;
    }
    GaugeBlock g = blocks.get(blockIdx);
    g.flying = true;

    if (!removing) {
      this.baseStackH = getSeatedHeight();
      float curAngle = getBarAngleFromH(this.baseStackH);
      float stackX = getRightRollerX(curAngle);
      startX = g.boxX;
      startY = g.boxY;
      startZ = g.boxZ;
      stageX = stackX;
      stageY = -(this.baseStackH + g.thick * 0.5f + 2.0f);
      stageZ = 56.0f;
      endX   = stackX;
      endY   = -(this.baseStackH + g.thick * 0.5f);
      endZ   = 0.0f;
    } else {
      // Top block is already popped from stackIndices, so getSeatedHeight() is the exact height below it
      this.baseStackH = getSeatedHeight();
      float origAngle = getBarAngleFromH(this.baseStackH + g.thick);
      float origStackX = getRightRollerX(origAngle);
      startX = origStackX;
      startY = -(this.baseStackH + g.thick * 0.5f);
      startZ = 0.0f;
      stageX = origStackX;
      stageY = -(this.baseStackH + g.thick * 0.5f + 3.0f);
      stageZ = 56.0f;
      endX   = g.boxX;
      endY   = g.boxY;
      endZ   = g.boxZ;
    }
    curX = startX; curY = startY; curZ = startZ; rotY = 0;
  }

  void update(float dt) {
    t += dt / duration;
    if (t > 1.0f) t = 1.0f;

    GaugeBlock g = blocks.get(blockIdx);
    if (!removing) {
      float liveStackX = getRightRollerX(getBarAngleFromH(baseStackH + g.thick));
      stageX = liveStackX;
      endX = liveStackX;

      if (t < 0.22f) {
        // Phase 1: Lift vertically out of velvet slot
        float u = easeOutCubic(t / 0.22f);
        curX = startX;
        curY = lerp(startY, min(startY, stageY) - 68.0f, u);
        curZ = startZ;
        rotY = 0;
        rollerLift = 0;
      } else if (t < 0.68f) {
        // Phase 2: Parabolic arc over bench to front staging point
        float u = easeInOutCubic((t - 0.22f) / 0.46f);
        float liftY = min(startY, stageY) - 68.0f;
        curX = lerp(startX, stageX, u);
        curZ = lerp(startZ, stageZ, u);
        float arc = sin(u * PI) * 44.0f;
        curY = lerp(liftY, stageY, u) - arc;
        rotY = sin(u * PI) * 0.22f;
        rollerLift = 0;
      } else if (t < 0.88f) {
        // Phase 3: Slight roller clearance lift, slide block straight underneath
        float u = easeInOutCubic((t - 0.68f) / 0.20f);
        curX = stageX;
        curY = lerp(stageY, endY, u);
        curZ = lerp(stageZ, endZ, u);
        rotY = 0;
        rollerLift = (g.thick + 3.0f) * smoothStep(0.0f, 0.35f, u);
      } else {
        // Phase 4: Authentic wringing oscillation & lower roller flush
        float u = (t - 0.88f) / 0.12f;
        float wring = sin(u * TWO_PI * 1.5f) * (1.0f - u);
        curX = endX + wring * 2.5f;
        curY = endY;
        curZ = endZ;
        rotY = wring * 0.16f;
        rollerLift = lerp(g.thick + 3.0f, g.thick, easeOutCubic(u));
      }
    } else {
      float origStackX = getRightRollerX(getBarAngleFromH(baseStackH + g.thick));
      startX = origStackX;
      stageX = origStackX;

      if (t < 0.22f) {
        // Slide straight out from beneath right roller
        float u = easeOutCubic(t / 0.22f);
        curX = startX;
        curY = lerp(startY, stageY, u);
        curZ = lerp(startZ, stageZ, u);
        rotY = 0;
        rollerLift = lerp(g.thick + 2.5f, 0.0f, u);
      } else if (t < 0.76f) {
        // Parabolic arc back over wooden box slot
        float u = easeInOutCubic((t - 0.22f) / 0.54f);
        float dropTopY = min(stageY, endY) - 65.0f;
        curX = lerp(stageX, endX, u);
        curZ = lerp(stageZ, endZ, u);
        curY = lerp(stageY, dropTopY, u) - sin(u * PI) * 42.0f;
        rotY = -sin(u * PI) * 0.20f;
        rollerLift = 0;
      } else {
        // Lower gently into velvet slot
        float u = easeInOutCubic((t - 0.76f) / 0.24f);
        float dropTopY = min(stageY, endY) - 65.0f;
        curX = endX;
        curY = lerp(dropTopY, endY, u);
        curZ = endZ;
        rotY = 0;
        rollerLift = 0;
      }
    }
  }
}

// -------------------- SETUP & SETTINGS --------------------
void settings() {
  fullScreen(P3D);
}

void setup() {
  orientation(LANDSCAPE);
  initBlocks();
  refreshTargetCombo();
  updateLayout();
  lastMillis = millis();
  setCameraPreset(true);
}

void initBlocks() {
  blocks.clear();
  stackIndices.clear();
  pendingOps.clear();
  activeFly = null;
  for (int i = 0; i < GAUGE_SIZES.length; i++) {
    int r = i / 8;
    int c = i % 8;
    blocks.add(new GaugeBlock(i, GAUGE_SIZES[i], GAUGE_LABELS[i], r, c));
  }
}

// -------------------- MAIN LOOP --------------------
void draw() {
  if (width != lastW || height != lastH) {
    updateLayout();
  }
  int now = millis();
  float dt = constrain((now - lastMillis) / 1000.0f, 0.001f, 0.06f);
  lastMillis = now;

  updateSimulation(dt);
  render3DScene();
  render2DHUD();
}

void updateSimulation(float dt) {
  // Smooth camera transitions
  curYaw      = lerp(curYaw, targetYaw, min(1.0f, dt * 6.5f));
  curPitch    = lerp(curPitch, targetPitch, min(1.0f, dt * 6.5f));
  curDist     = lerp(curDist, targetDist, min(1.0f, dt * 6.5f));
  curTargetX  = lerp(curTargetX, tgtTargetX, min(1.0f, dt * 6.5f));
  curTargetY  = lerp(curTargetY, tgtTargetY, min(1.0f, dt * 6.5f));
  curTargetZ  = lerp(curTargetZ, tgtTargetZ, min(1.0f, dt * 6.5f));

  // Process active flying slip gauge animation queue
  if (activeFly == null && pendingOps.size() > 0) {
    PendingOp op = pendingOps.remove(0);
    if (!op.removing) {
      GaugeBlock g = blocks.get(op.blockIdx);
      if (!g.used && !g.flying) {
        activeFly = new FlyingGauge(op.blockIdx, false, autoTuning);
      }
    } else {
      if (stackIndices.size() > 0) {
        int topIdx = stackIndices.remove(stackIndices.size() - 1);
        activeFly = new FlyingGauge(topIdx, true, autoTuning);
      }
    }
  }

  if (activeFly != null) {
    activeFly.update(dt);
    if (activeFly.t >= 1.0f) {
      GaugeBlock g = blocks.get(activeFly.blockIdx);
      boolean wasRemoving = activeFly.removing;
      if (!wasRemoving) {
        stackIndices.add(activeFly.blockIdx);
        g.used = true;
        g.flying = false;
        float hNow = getSeatedHeight();
        wringFlash = 1.0f;
        wringFlashY = -(hNow - g.thick);
        wringFlashX = getRightRollerX(getBarAngleFromH(hNow));
        curH = hNow;
      } else {
        g.used = false;
        g.flying = false;
      }
      rollerLift = 0.0f;
      activeFly = null;

      // Keep status banner fresh after each block completes its move
      if (autoTuning && pendingOps.size() == 0) {
        autoTuning = false;
        float hFin = getSeatedHeight();
        float angFin = degrees(getBarAngleFromH(hFin));
        statusBanner = "AUTO TUNED ✓  " + comboShortStr + " = " + nf(hFin, 1, 2) + " mm  |  θ = " + nf(angFin, 1, 2) + "°  |  Dial = 0.00 mm";
        setCameraPreset(targetYaw > 0.1f, hFin);
      } else if (!autoDemo && !autoTuning) {
        float hNow = getSeatedHeight();
        float angNow = degrees(getBarAngleFromH(hNow));
        if (abs(angNow - targetAngleDeg) <= 0.05f) {
          statusBanner = "MATCHED ✓  Stack = " + nf(hNow, 1, 2) + " mm  |  θ = " + nf(angNow, 1, 2) + "°  |  Dial = 0.00 mm";
        } else {
          statusBanner = (wasRemoving ? "Returned " : "Seated ") + g.lbl + " mm  |  Stack = " + nf(hNow, 1, 2) + " mm  |  θ = " + nf(angNow, 1, 2) + "°  (Tap AUTO TUNE)";
        }
      }
    }
  }

  // Smooth sine bar height tracking
  float targetH = getSeatedHeight() + ((activeFly != null && !activeFly.removing) ? rollerLift : 0.0f);
  if (activeFly != null && activeFly.removing) {
    targetH = getSeatedHeight() + rollerLift;
  }
  curH = lerp(curH, targetH, min(1.0f, dt * 12.0f));
  if (abs(curH - targetH) < 0.02f) curH = targetH;

  if (wringFlash > 0) wringFlash = max(0.0f, wringFlash - dt * 1.8f);

  // Component drop animation
  if (compPlaced) {
    compAnim = min(1.0f, compAnim + dt * 1.35f);
  } else {
    compAnim = max(0.0f, compAnim - dt * 2.5f);
  }

  // Dial gauge sweep along component top surface
  if (stage == STAGE_DIAL && dialSweeping) {
    float spd = 0.24f;
    dialU += dialDir * spd * dt;
    if (dialU >= 0.92f) {
      dialU = 0.92f;
      dialDir = -1;
    } else if (dialU <= 0.08f) {
      dialU = 0.08f;
      dialDir = 1;
    }
  }

  // Auto-demo choreography
  if (autoDemo) {
    updateAutoDemo(dt);
  }
}

void updateAutoDemo(float dt) {
  demoTimer += dt;
  if (demoPhase == 0) {
    stage = STAGE_OVERVIEW;
    statusBanner = "STEP 1: Sine bar L=" + int(barL) + " mm, equal rollers d=" + int(ROLLER_R * 2) + " mm on surface plate";
    if (demoTimer > 2.0f) {
      stage = STAGE_SLIPBOX;
      clearStackImmediate();
      demoHeldIdx = -1;
      if (targetCombo.size() >= 2) {
        for (int i = 0; i < targetCombo.size() - 1; i++) {
          pendingOps.add(new PendingOp(targetCombo.get(i), false));
        }
        demoHeldIdx = targetCombo.get(targetCombo.size() - 1);
      } else {
        for (int i = 0; i < targetCombo.size(); i++) {
          pendingOps.add(new PendingOp(targetCombo.get(i), false));
        }
      }
      setCameraPreset(true, getRequiredHeight());
      statusBanner = "STEP 2: Selecting slip gauges from box (trial stack, set: " + comboShortStr + ")";
      demoPhase = 1;
      demoTimer = 0;
    }
  } else if (demoPhase == 1) {
    if (activeFly == null && pendingOps.size() == 0 && demoTimer > 1.0f) {
      stage = STAGE_COMPONENT;
      compPlaced = true;
      compAnim = 0.0f;
      statusBanner = "STEP 3: Placing tapered component onto angled sine bar surface";
      demoPhase = 2;
      demoTimer = 0;
    }
  } else if (demoPhase == 2) {
    if (compAnim >= 0.99f && demoTimer > 1.1f) {
      stage = STAGE_DIAL;
      dialU = 0.08f;
      dialDir = 1;
      dialSweeping = true;
      setCameraPreset(false, getRequiredHeight());
      if (demoHeldIdx >= 0) {
        statusBanner = "STEP 4: Dial detects tilt! Need final " + blocks.get(demoHeldIdx).lbl + " mm block";
      } else {
        statusBanner = "STEP 4: Checking parallelism across component top face with dial gauge";
      }
      demoPhase = 3;
      demoTimer = 0;
    }
  } else if (demoPhase == 3) {
    if (dialU >= 0.91f && demoTimer > 1.0f) {
      if (demoHeldIdx >= 0) {
        setCameraPreset(true, getRequiredHeight());
        pendingOps.add(new PendingOp(demoHeldIdx, false));
        statusBanner = "STEP 5: Wringing final " + blocks.get(demoHeldIdx).lbl + " mm block from box to zero the dial";
        demoHeldIdx = -1;
        demoPhase = 4;
        demoTimer = 0;
      } else {
        statusBanner = "DONE ✓  " + comboShortStr + " = " + nf(getSeatedHeight(), 1, 2) + " mm  |  θ = " + nf(getBarAngleDeg(), 1, 2) + "°  |  Dial = 0.00 mm";
        autoDemo = false;
      }
    }
  } else if (demoPhase == 4) {
    if (activeFly == null && pendingOps.size() == 0 && demoTimer > 0.7f) {
      setCameraPreset(false, getSeatedHeight());
      dialU = 0.08f;
      dialDir = 1;
      dialSweeping = true;
      statusBanner = "VERIFIED ✓  " + comboShortStr + " = " + nf(getSeatedHeight(), 1, 2) + " mm  |  θ = " + nf(getBarAngleDeg(), 1, 2) + "°  |  Dial = 0.00 mm";
      demoPhase = 5;
      demoTimer = 0;
    }
  } else if (demoPhase == 5) {
    if (dialU >= 0.91f && demoTimer > 2.2f) {
      autoDemo = false;
    }
  }
}

// -------------------- EXACT GEOMETRY & COMBO HELPERS --------------------
float getRequiredHeight() {
  return barL * sin(radians(targetAngleDeg));
}

float getSeatedHeight() {
  int cents = 0;
  for (int i = 0; i < stackIndices.size(); i++) {
    cents += round(blocks.get(stackIndices.get(i)).thick * 100.0f);
  }
  return cents / 100.0f;
}

float getBarAngleFromH(float hVal) {
  float ratio = constrain(hVal / barL, 0.0f, 0.92f);
  return asin(ratio);
}

float getBarAngleDeg() {
  return degrees(getBarAngleFromH(curH));
}

float getLeftRollerX() {
  return -barL * 0.5f;
}

float getRightRollerX(float theta) {
  return getLeftRollerX() + barL * cos(theta);
}

void localToWorld(float lx, float ly, float theta, float[] outXZ) {
  float x1 = getLeftRollerX();
  float y1 = -ROLLER_R;
  float ct = cos(theta);
  float st = sin(theta);
  outXZ[0] = x1 + lx * ct + ly * st;
  outXZ[1] = y1 - lx * st + ly * ct;
}

void getCompGeom(float[] out) {
  float compLen = barL * 0.62f;
  float x0 = (barL - compLen) * 0.5f;
  float x1 = x0 + compLen;
  float tRight = 18.0f;
  float tLeft = tRight + compLen * tan(radians(targetAngleDeg));
  out[0] = x0; out[1] = x1; out[2] = compLen; out[3] = tLeft; out[4] = tRight;
}

void getCompTopWorld(float u, float theta, float[] outXY) {
  float[] cg = new float[5];
  getCompGeom(cg);
  float lx = lerp(cg[0], cg[1], u);
  float ly = BAR_TOP - lerp(cg[3], cg[4], u);
  localToWorld(lx, ly, theta, outXY);
}

// Compute minimum-block exact slip gauge combination using integer hundredths
ArrayList<Integer> computeOptimalBlocks(float hTarget) {
  ArrayList<Integer> res = new ArrayList<Integer>();
  int remCents = round(hTarget * 100.0f);
  for (int i = 0; i < GAUGE_SIZES.length; i++) {
    int blockCents = round(GAUGE_SIZES[i] * 100.0f);
    if (blockCents <= remCents) {
      res.add(i);
      remCents -= blockCents;
    }
    if (remCents <= 0) break;
  }
  return res;
}

void refreshTargetCombo() {
  targetCombo = computeOptimalBlocks(getRequiredHeight());
  for (int i = 0; i < inTargetCombo.length; i++) inTargetCombo[i] = false;
  int sumCents = 0;
  String sb = "";
  for (int i = 0; i < targetCombo.size(); i++) {
    int idx = targetCombo.get(i);
    inTargetCombo[idx] = true;
    sumCents += round(GAUGE_SIZES[idx] * 100.0f);
    if (i > 0) sb += " + ";
    sb += GAUGE_LABELS[idx];
  }
  targetComboSum = sumCents / 100.0f;
  targetComboAngleDeg = degrees(getBarAngleFromH(targetComboSum));
  comboShortStr = sb;
}

void finishActiveFlyNow() {
  if (activeFly == null) return;
  GaugeBlock g = blocks.get(activeFly.blockIdx);
  if (!activeFly.removing) {
    stackIndices.add(activeFly.blockIdx);
    g.used = true;
  } else {
    g.used = false;
  }
  g.flying = false;
  rollerLift = 0.0f;
  activeFly = null;
  curH = getSeatedHeight();
}

// Smart AUTO TUNE: keeps valid bottom blocks, pops extra/wrong ones, wrings missing ones
void startAutoTune() {
  autoDemo = false;
  pendingOps.clear();
  finishActiveFlyNow();
  refreshTargetCombo();

  ArrayList<Integer> remNeeded = new ArrayList<Integer>();
  for (int i = 0; i < targetCombo.size(); i++) remNeeded.add(targetCombo.get(i));

  int cutIdx = stackIndices.size();
  for (int i = 0; i < stackIndices.size(); i++) {
    int bIdx = stackIndices.get(i);
    int foundPos = remNeeded.indexOf(Integer.valueOf(bIdx));
    if (foundPos >= 0) {
      remNeeded.remove(foundPos);
    } else {
      cutIdx = i;
      break;
    }
  }

  int numToRemove = stackIndices.size() - cutIdx;
  if (numToRemove == 0 && remNeeded.size() == 0) {
    autoTuning = false;
    float hNow = getSeatedHeight();
    statusBanner = "ALREADY TUNED ✓  " + comboShortStr + " = " + nf(hNow, 1, 2) + " mm  |  θ = " + nf(degrees(getBarAngleFromH(hNow)), 1, 2) + "°  |  Dial = 0.00 mm";
    return;
  }

  for (int k = 0; k < numToRemove; k++) {
    pendingOps.add(new PendingOp(-1, true));
  }
  for (int i = 0; i < remNeeded.size(); i++) {
    pendingOps.add(new PendingOp(remNeeded.get(i), false));
  }

  autoTuning = true;
  if (stage == STAGE_OVERVIEW) stage = STAGE_SLIPBOX;
  setCameraPreset(true, max(curH, targetComboSum));
  statusBanner = "AUTO TUNING to " + comboShortStr + " = " + nf(targetComboSum, 1, 2) + " mm  (θ = " + nf(targetComboAngleDeg, 1, 2) + "°)...";
}

// -------------------- 3D SCENE RENDERING --------------------
void render3DScene() {
  background(244, 238, 198);

  hint(ENABLE_DEPTH_TEST);
  perspective(PI / 3.0f, (float)width / (float)height, 10.0f, 3800.0f);

  float camX = curTargetX + curDist * cos(curPitch) * sin(curYaw);
  float camY = curTargetY + curDist * sin(curPitch);
  float camZ = curTargetZ + curDist * cos(curPitch) * cos(curYaw);
  camera(camX, camY, camZ, curTargetX, curTargetY, curTargetZ, 0, 1, 0);

  ambientLight(118, 118, 116);
  directionalLight(255, 250, 235, -0.45f, 0.72f, -0.55f);
  directionalLight(165, 190, 220, 0.6f, 0.25f, 0.55f);

  float theta = getBarAngleFromH(curH);
  float xL = getLeftRollerX();
  float xR = getRightRollerX(theta);

  drawWorkbenchAndSurfacePlate();
  drawSlipGaugeBox();
  drawSeatedSlipGaugeStack(xR);

  if (activeFly != null) {
    drawFlyingSlipGauge(activeFly);
  }

  if (wringFlash > 0.01f) {
    pushMatrix();
    translate(wringFlashX, wringFlashY, 0);
    rotateX(HALF_PI);
    noFill();
    stroke(30, 195, 225, wringFlash * 230);
    strokeWeight(2.6f);
    float ringR = 16.0f + (1.0f - wringFlash) * 26.0f;
    ellipse(0, 0, ringR * 2, ringR * 2);
    popMatrix();
  }

  drawSineBarAssembly(xL, theta);

  if (stage == STAGE_DIAL) {
    drawDialGaugeAssembly(theta);
  }

  recordProjections(xL, xR, theta);
}

void drawWorkbenchAndSurfacePlate() {
  noStroke();
  fill(215, 206, 172);
  pushMatrix();
  translate(105, 148, 0);
  box(780, 14, 300);
  popMatrix();

  fill(175, 166, 138);
  pushMatrix();
  translate(BOX_CX, 70, BOX_CZ);
  box(BOX_W + 24, 140, BOX_D + 24);
  popMatrix();

  // Black Surface Plate (top plane EXACTLY at Y = 0)
  stroke(50, 56, 66);
  strokeWeight(1.0f);
  fill(26, 30, 36);
  pushMatrix();
  translate(0, PLATE_H * 0.5f, 0);
  box(PLATE_W, PLATE_H, PLATE_D);
  popMatrix();

  stroke(75, 86, 100);
  strokeWeight(1.5f);
  noFill();
  pushMatrix();
  translate(0, 0.2f, 0);
  rotateX(HALF_PI);
  rect(-PLATE_W * 0.5f + 1, -PLATE_D * 0.5f + 1, PLATE_W - 2, PLATE_D - 2);
  popMatrix();

  // Blue cast-iron stand legs
  noStroke();
  fill(36, 62, 212);
  float legY = PLATE_H + 52.0f;
  float legH = 104.0f;
  float[] legXs = { -142.0f, 142.0f };
  float[] legZs = { -44.0f, 44.0f };
  for (int i = 0; i < 2; i++) {
    for (int j = 0; j < 2; j++) {
      pushMatrix();
      translate(legXs[i], PLATE_H + 5, legZs[j]);
      box(26, 10, 26);
      popMatrix();
      pushMatrix();
      translate(legXs[i], legY, legZs[j]);
      box(14, legH, 14);
      popMatrix();
      pushMatrix();
      translate(legXs[i], PLATE_H + legH - 4, legZs[j]);
      box(32, 8, 32);
      popMatrix();
    }
  }
  pushMatrix(); translate(0, PLATE_H + 26, -44); box(284, 11, 10); popMatrix();
  pushMatrix(); translate(0, PLATE_H + 26, 44);  box(284, 11, 10); popMatrix();
  pushMatrix(); translate(-142, PLATE_H + 26, 0); box(10, 11, 88); popMatrix();
  pushMatrix(); translate(142, PLATE_H + 26, 0);  box(10, 11, 88); popMatrix();
}

void drawSlipGaugeBox() {
  stroke(62, 32, 16);
  strokeWeight(0.8f);
  fill(116, 62, 28);
  pushMatrix(); translate(BOX_CX, -6.0f, BOX_CZ); box(BOX_W, 12.0f, BOX_D); popMatrix();
  pushMatrix(); translate(BOX_CX, -14.0f, BOX_CZ + BOX_D * 0.5f - 5); box(BOX_W, 28.0f, 10.0f); popMatrix();
  pushMatrix(); translate(BOX_CX, -14.0f, BOX_CZ - BOX_D * 0.5f + 5); box(BOX_W, 28.0f, 10.0f); popMatrix();
  pushMatrix(); translate(BOX_CX - BOX_W * 0.5f + 5, -14.0f, BOX_CZ); box(10.0f, 28.0f, BOX_D - 20); popMatrix();
  pushMatrix(); translate(BOX_CX + BOX_W * 0.5f - 5, -14.0f, BOX_CZ); box(10.0f, 28.0f, BOX_D - 20); popMatrix();

  noStroke();
  fill(22, 68, 52);
  pushMatrix(); translate(BOX_CX, BOX_FLOOR + 0.5f, BOX_CZ); box(BOX_W - 22, 1.0f, BOX_D - 22); popMatrix();

  fill(206, 174, 72);
  for (int h = -1; h <= 1; h += 2) {
    pushMatrix(); translate(BOX_CX + h * 58, -28.0f, BOX_CZ - BOX_D * 0.5f + 2); box(20, 6, 8); popMatrix();
  }

  // Opened hinged wooden lid angled back (-108 deg)
  pushMatrix();
  translate(BOX_CX, -28.0f, BOX_CZ - BOX_D * 0.5f + 2);
  rotateX(radians(-108.0f));
  fill(102, 54, 24);
  stroke(58, 30, 14);
  strokeWeight(0.8f);
  translate(0, 0, BOX_D * 0.5f);
  box(BOX_W, 8.0f, BOX_D);
  noStroke();
  fill(18, 56, 44);
  translate(0, 4.4f, 0);
  box(BOX_W - 22, 1.2f, BOX_D - 22);
  fill(218, 184, 78);
  translate(0, 0.9f, -10);
  box(102, 1.0f, 20);
  popMatrix();

  pushMatrix();
  translate(BOX_CX, -96.0f, BOX_CZ - BOX_D * 0.5f - 10);
  scBoxTitle[0] = screenX(0, 0, 0);
  scBoxTitle[1] = screenY(0, 0, 0);
  popMatrix();

  fill(212, 178, 74);
  pushMatrix(); translate(BOX_CX, -18.0f, BOX_CZ + BOX_D * 0.5f + 1.5f); box(26, 10, 4); popMatrix();

  // Draw all 24 slots and standing blocks inside the wooden box
  for (int i = 0; i < blocks.size(); i++) {
    GaugeBlock g = blocks.get(i);
    boolean isRec = inTargetCombo[i];

    // Gold base border for blocks that belong to the recommended combination
    noStroke();
    fill(isRec && !g.used ? color(242, 186, 28) : color(12, 38, 28));
    pushMatrix();
    translate(g.boxX, BOX_FLOOR + 1.2f, g.boxZ);
    box(isRec && !g.used ? 19.5f : 17.5f, 1.4f, isRec && !g.used ? 29.0f : 26.5f);
    popMatrix();

    pushMatrix();
    translate(g.boxX, g.boxY, g.boxZ);
    g.scX = screenX(0, 0, 0);
    g.scY = screenY(0, 0, 0);
    popMatrix();

    if (!g.used && !g.flying) {
      drawMetallicBlock(g.boxX, g.boxY, g.boxZ, 14.5f, g.dispH, 22.0f, g.thick, false, isRec);
    }
  }
}

void drawSeatedSlipGaugeStack(float stackX) {
  float accH = 0.0f;
  for (int i = 0; i < stackIndices.size(); i++) {
    int idx = stackIndices.get(i);
    GaugeBlock g = blocks.get(idx);
    float drawH = g.thick;
    float cy = -(accH + drawH * 0.5f);
    boolean isTop = (i == stackIndices.size() - 1);
    drawMetallicBlock(stackX, cy, 0, 26.0f, max(drawH, 0.9f), 32.0f, g.thick, isTop, false);

    pushMatrix();
    translate(stackX, cy, 0);
    g.scStackX = screenX(0, 0, 0);
    g.scStackY = screenY(0, 0, 0);
    popMatrix();

    accH += drawH;
  }
}

void drawFlyingSlipGauge(FlyingGauge fg) {
  GaugeBlock g = blocks.get(fg.blockIdx);
  float flyH = lerp(g.dispH, max(g.thick, 1.6f), fg.removing ? (1.0f - fg.t) : smoothStep(0.1f, 0.72f, fg.t));
  float flyW = lerp(14.5f, 26.0f, fg.removing ? (1.0f - fg.t) : fg.t);
  float flyD = lerp(22.0f, 32.0f, fg.removing ? (1.0f - fg.t) : fg.t);

  pushMatrix();
  translate(fg.curX, fg.curY, fg.curZ);
  rotateY(fg.rotY);
  stroke(22, 168, 225);
  strokeWeight(1.5f);
  fill(218, 226, 236);
  box(flyW, flyH, flyD);
  popMatrix();
}

void drawMetallicBlock(float cx, float cy, float cz, float bw, float bh, float bd, float thickVal, boolean highlightTop, boolean highlightRec) {
  if (thickVal < 0.99f) {
    fill(210, 198, 168);
  } else if (thickVal < 9.9f) {
    fill(198, 206, 218);
  } else {
    fill(208, 214, 222);
  }
  if (highlightTop) {
    stroke(34, 158, 188);
    strokeWeight(1.5f);
  } else if (highlightRec) {
    stroke(236, 174, 20);
    strokeWeight(1.6f);
  } else {
    stroke(62, 68, 78);
    strokeWeight(0.9f);
  }
  pushMatrix();
  translate(cx, cy, cz);
  box(bw, bh, bd);
  popMatrix();
}

void drawSineBarAssembly(float xL, float theta) {
  pushMatrix();
  translate(xL, -ROLLER_R, 0);
  rotateZ(-theta);

  drawRoller(0, 0, ROLLER_R, BAR_HALF_D * 2.0f + 2.0f);
  drawRoller(barL, 0, ROLLER_R, BAR_HALF_D * 2.0f + 2.0f);

  drawSineBarBodyWithHoles(barL, BAR_TOP, BAR_BOT, BAR_HALF_D);

  fill(128, 134, 144);
  stroke(52, 56, 62);
  strokeWeight(0.9f);
  pushMatrix(); translate(0, -10.5f, 0); box(18.0f, 5.0f, BAR_HALF_D * 2.0f); popMatrix();
  pushMatrix(); translate(barL, -10.5f, 0); box(18.0f, 5.0f, BAR_HALF_D * 2.0f); popMatrix();

  fill(116, 122, 132);
  pushMatrix(); translate(-11.0f, BAR_TOP - 4.0f, 0); box(6.0f, 8.0f, BAR_HALF_D * 2.0f - 4); popMatrix();

  if (stage >= STAGE_COMPONENT || compAnim > 0.01f) {
    float hoverDist = (1.0f - easeOutCubic(compAnim)) * 72.0f;
    float[] cg = new float[5];
    getCompGeom(cg);
    float x0 = cg[0], x1 = cg[1], tL = cg[3], tR = cg[4];

    int cr    = round(lerp(228, 10, compAnim));
    int cgCol = round(lerp(36, 108, compAnim));
    int cb    = round(lerp(36, 178, compAnim));

    pushMatrix();
    translate(0, -hoverDist, 0);
    drawTaperComponent(x0, x1, BAR_TOP, tL, tR, 26.0f, color(cr, cgCol, cb));
    scCompLabel[0] = screenX((x0 + x1) * 0.5f, BAR_TOP - (tL + tR) * 0.25f, 14.0f);
    scCompLabel[1] = screenY((x0 + x1) * 0.5f, BAR_TOP - (tL + tR) * 0.25f, 14.0f);
    popMatrix();
  }

  popMatrix();
}

void drawRoller(float cx, float cy, float r, float depth) {
  int segs = 28;
  float hz = depth * 0.5f;

  noStroke();
  fill(172, 178, 188);
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    normal(cos(a), sin(a), 0);
    vertex(cx + cos(a) * r, cy + sin(a) * r, -hz);
    vertex(cx + cos(a) * r, cy + sin(a) * r, hz);
  }
  endShape();

  stroke(58, 62, 70);
  strokeWeight(1.0f);
  fill(152, 158, 168);
  beginShape();
  for (int i = 0; i < segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(cx + cos(a) * r, cy + sin(a) * r, hz);
  }
  endShape(CLOSE);
  beginShape();
  for (int i = 0; i < segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(cx + cos(a) * r, cy + sin(a) * r, -hz);
  }
  endShape(CLOSE);

  fill(40, 44, 52);
  noStroke();
  pushMatrix(); translate(cx, cy, hz + 0.5f); ellipse(0, 0, 4.2f, 4.2f); popMatrix();
  pushMatrix(); translate(cx, cy, -hz - 0.5f); ellipse(0, 0, 4.2f, 4.2f); popMatrix();
}

// Watertight steel sine bar with 4 true see-through circular relief holes
void drawSineBarBodyWithHoles(float L, float yTop, float yBot, float hz) {
  float xMin = -15.0f;
  float xMax = L + 15.0f;
  float holeStart = (L <= 110) ? 16.0f : 22.0f;
  float holeEnd   = L - holeStart;
  float barH      = yBot - yTop;
  int numHoles    = 4;
  float bayW      = (holeEnd - holeStart) / numHoles;
  float hw        = bayW * 0.5f;
  float hh        = barH * 0.5f;
  float cy        = (yTop + yBot) * 0.5f;
  float holeR     = min(hw, hh) * 0.58f;

  stroke(52, 56, 62);
  strokeWeight(0.9f);
  fill(146, 152, 160);

  pushMatrix(); translate((xMin + holeStart) * 0.5f, cy, 0); box(holeStart - xMin, barH, hz * 2.0f); popMatrix();
  pushMatrix(); translate((holeEnd + xMax) * 0.5f, cy, 0);   box(xMax - holeEnd, barH, hz * 2.0f);   popMatrix();

  noStroke();
  fill(164, 170, 178);
  beginShape(QUADS);
  normal(0, -1, 0);
  vertex(holeStart, yTop, -hz); vertex(holeEnd, yTop, -hz);
  vertex(holeEnd, yTop, hz);    vertex(holeStart, yTop, hz);
  normal(0, 1, 0);
  vertex(holeStart, yBot, hz);  vertex(holeEnd, yBot, hz);
  vertex(holeEnd, yBot, -hz);   vertex(holeStart, yBot, -hz);
  endShape();

  stroke(52, 56, 62);
  strokeWeight(0.9f);
  line(holeStart, yTop, hz, holeEnd, yTop, hz);
  line(holeStart, yBot, hz, holeEnd, yBot, hz);
  line(holeStart, yTop, -hz, holeEnd, yTop, -hz);
  line(holeStart, yBot, -hz, holeEnd, yBot, -hz);

  int segs = 32;
  for (int h = 0; h < numHoles; h++) {
    float cx = holeStart + (h + 0.5f) * bayW;

    for (int side = -1; side <= 1; side += 2) {
      float zf = side * hz;
      noStroke();
      fill(side > 0 ? 150 : 136, side > 0 ? 156 : 142, side > 0 ? 164 : 150);
      beginShape(TRIANGLES);
      normal(0, 0, side);
      for (int k = 0; k < segs; k++) {
        float a0 = TWO_PI * k / segs;
        float a1 = TWO_PI * (k + 1) / segs;
        float dx0 = cos(a0), dy0 = sin(a0);
        float dx1 = cos(a1), dy1 = sin(a1);
        float ix0 = cx + dx0 * holeR, iy0 = cy + dy0 * holeR;
        float ix1 = cx + dx1 * holeR, iy1 = cy + dy1 * holeR;

        float t0x = (abs(dx0) > 1e-4f) ? hw / abs(dx0) : 1e6f;
        float t0y = (abs(dy0) > 1e-4f) ? hh / abs(dy0) : 1e6f;
        float t0 = min(t0x, t0y);
        float bx0 = cx + dx0 * t0, by0 = cy + dy0 * t0;

        float t1x = (abs(dx1) > 1e-4f) ? hw / abs(dx1) : 1e6f;
        float t1y = (abs(dy1) > 1e-4f) ? hh / abs(dy1) : 1e6f;
        float t1 = min(t1x, t1y);
        float bx1 = cx + dx1 * t1, by1 = cy + dy1 * t1;

        boolean v0 = (t0x < t0y);
        boolean v1 = (t1x < t1y);
        if (v0 == v1) {
          vertex(ix0, iy0, zf); vertex(bx0, by0, zf); vertex(bx1, by1, zf);
          vertex(ix0, iy0, zf); vertex(bx1, by1, zf); vertex(ix1, iy1, zf);
        } else {
          float amid = 0.5f * (a0 + a1);
          float cornerX = cx + ((cos(amid) >= 0) ? hw : -hw);
          float cornerY = cy + ((sin(amid) >= 0) ? hh : -hh);
          vertex(ix0, iy0, zf); vertex(bx0, by0, zf); vertex(cornerX, cornerY, zf);
          vertex(ix0, iy0, zf); vertex(cornerX, cornerY, zf); vertex(bx1, by1, zf);
          vertex(ix0, iy0, zf); vertex(bx1, by1, zf); vertex(ix1, iy1, zf);
        }
      }
      endShape();
    }

    noStroke();
    fill(102, 108, 118);
    beginShape(QUAD_STRIP);
    for (int k = 0; k <= segs; k++) {
      float a = TWO_PI * k / segs;
      float dx = cos(a), dy = sin(a);
      normal(-dx, -dy, 0);
      vertex(cx + dx * holeR, cy + dy * holeR, -hz);
      vertex(cx + dx * holeR, cy + dy * holeR, hz);
    }
    endShape();

    stroke(46, 50, 56);
    strokeWeight(1.1f);
    noFill();
    beginShape();
    for (int k = 0; k < segs; k++) {
      float a = TWO_PI * k / segs;
      vertex(cx + cos(a) * holeR, cy + sin(a) * holeR, hz + 0.25f);
    }
    endShape(CLOSE);
    beginShape();
    for (int k = 0; k < segs; k++) {
      float a = TWO_PI * k / segs;
      vertex(cx + cos(a) * holeR, cy + sin(a) * holeR, -hz - 0.25f);
    }
    endShape(CLOSE);
  }
}

void drawTaperComponent(float x0, float x1, float yBase, float tL, float tR, float depth, int col) {
  float hz = depth * 0.5f;
  float yTL = yBase - tL;
  float yTR = yBase - tR;

  stroke(22, 34, 48);
  strokeWeight(1.1f);
  fill(col);

  beginShape();
  normal(0, 0, 1);
  vertex(x0, yBase, hz); vertex(x1, yBase, hz);
  vertex(x1, yTR, hz);   vertex(x0, yTL, hz);
  endShape(CLOSE);

  beginShape();
  normal(0, 0, -1);
  vertex(x0, yBase, -hz); vertex(x0, yTL, -hz);
  vertex(x1, yTR, -hz);   vertex(x1, yBase, -hz);
  endShape(CLOSE);

  fill(red(col) + 18, green(col) + 18, blue(col) + 18);
  beginShape(QUADS);
  vertex(x0, yTL, -hz); vertex(x1, yTR, -hz);
  vertex(x1, yTR, hz);  vertex(x0, yTL, hz);
  endShape();

  fill(col);
  beginShape(QUADS);
  normal(0, 1, 0);
  vertex(x0, yBase, hz);  vertex(x1, yBase, hz);
  vertex(x1, yBase, -hz); vertex(x0, yBase, -hz);
  endShape();

  beginShape(QUADS);
  normal(-1, 0, 0);
  vertex(x0, yBase, -hz); vertex(x0, yBase, hz);
  vertex(x0, yTL, hz);    vertex(x0, yTL, -hz);
  endShape();

  beginShape(QUADS);
  normal(1, 0, 0);
  vertex(x1, yBase, hz);  vertex(x1, yBase, -hz);
  vertex(x1, yTR, -hz);   vertex(x1, yTR, hz);
  endShape();
}

void drawDialGaugeAssembly(float theta) {
  float[] pRef = new float[2];
  float[] pEnd = new float[2];
  float[] pCur = new float[2];
  getCompTopWorld(0.08f, theta, pRef);
  getCompTopWorld(0.92f, theta, pEnd);
  getCompTopWorld(dialU, theta, pCur);

  refSurfaceY = pRef[1];
  float curSurfX = pCur[0];
  float curSurfY = pCur[1];
  lastDialDisp = refSurfaceY - curSurfY;

  float dialCenterY = min(pRef[1], pEnd[1]) - 88.0f;
  float standZ = -48.0f;
  float postTopY = dialCenterY - 24.0f;

  // Magnetic stand base sitting flush on surface plate (Y = 0)
  stroke(25, 32, 42);
  strokeWeight(1.0f);
  fill(46, 54, 68);
  pushMatrix(); translate(curSurfX, -12.0f, standZ); box(44, 24, 34); popMatrix();
  fill(215, 36, 36);
  noStroke();
  pushMatrix(); translate(curSurfX, -12.0f, standZ + 18.0f); box(14, 7, 4); popMatrix();

  fill(188, 196, 206);
  float postH = -24.0f - postTopY;
  pushMatrix(); translate(curSurfX, -24.0f - postH * 0.5f, standZ); box(6.5f, postH, 6.5f); popMatrix();

  fill(56, 62, 74);
  pushMatrix(); translate(curSurfX, dialCenterY, standZ); box(16, 16, 14); popMatrix();

  fill(188, 196, 206);
  pushMatrix(); translate(curSurfX, dialCenterY, standZ * 0.5f); box(5.5f, 5.5f, abs(standZ)); popMatrix();

  // Dial Gauge Body
  float dialR = 23.0f;
  pushMatrix();
  translate(curSurfX, dialCenterY, 0);

  stroke(30, 34, 40);
  strokeWeight(1.0f);
  fill(32, 36, 44);
  drawCylinderZ(dialR + 2.5f, 14.0f, 28);

  fill(46, 52, 60);
  pushMatrix(); translate(0, -dialR - 8, 0); box(10, 14, 10); popMatrix();
  pushMatrix(); translate(dialR + 3, -12, 0); rotateZ(radians(45)); box(6, 10, 6); popMatrix();

  pushMatrix();
  translate(0, 0, 7.6f);
  noStroke();
  fill(252, 252, 252);
  ellipse(0, 0, dialR * 2, dialR * 2);
  translate(0, 0, 0.3f);
  fill(252, 234, 24);
  ellipse(0, 0, dialR * 1.18f, dialR * 1.18f);

  stroke(25, 25, 25);
  strokeWeight(1.2f);
  for (int i = 0; i < 20; i++) {
    float a = -HALF_PI + TWO_PI * i / 20.0f;
    float rIn = (i % 5 == 0) ? dialR * 0.72f : dialR * 0.84f;
    line(cos(a) * rIn, sin(a) * rIn, cos(a) * dialR * 0.96f, sin(a) * dialR * 0.96f);
  }
  float nAng = -HALF_PI + (lastDialDisp / 1.0f) * TWO_PI;
  stroke(18, 22, 28);
  strokeWeight(2.4f);
  translate(0, 0, 0.4f);
  line(-cos(nAng) * 5, -sin(nAng) * 5, cos(nAng) * (dialR * 0.86f), sin(nAng) * (dialR * 0.86f));
  fill(210, 42, 32);
  noStroke();
  ellipse(0, 0, 5.2f, 5.2f);
  popMatrix();

  dialHeadScreenX = screenX(0, -dialR - 14, 8);
  dialHeadScreenY = screenY(0, -dialR - 14, 8);

  fill(170, 176, 188);
  pushMatrix(); translate(0, dialR + 9, 0); box(9, 18, 9); popMatrix();
  popMatrix();

  float tipR = 3.2f;
  float sleeveBotY = dialCenterY + dialR + 18.0f;
  float tipCenterY = curSurfY - tipR;
  float rodH = max(4.0f, tipCenterY - sleeveBotY);
  noStroke();
  fill(222, 228, 236);
  pushMatrix(); translate(curSurfX, sleeveBotY + rodH * 0.5f, 0); box(4.2f, rodH, 4.2f); popMatrix();

  pushMatrix();
  translate(curSurfX, tipCenterY, 0);
  fill(220, 48, 52);
  sphere(tipR);
  popMatrix();
}

void drawCylinderZ(float r, float depth, int segs) {
  float hz = depth * 0.5f;
  beginShape(QUAD_STRIP);
  for (int i = 0; i <= segs; i++) {
    float a = TWO_PI * i / segs;
    normal(cos(a), sin(a), 0);
    vertex(cos(a) * r, sin(a) * r, -hz);
    vertex(cos(a) * r, sin(a) * r, hz);
  }
  endShape();
  beginShape();
  for (int i = 0; i < segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(cos(a) * r, sin(a) * r, hz);
  }
  endShape(CLOSE);
  beginShape();
  for (int i = 0; i < segs; i++) {
    float a = TWO_PI * i / segs;
    vertex(cos(a) * r, sin(a) * r, -hz);
  }
  endShape(CLOSE);
}

void recordProjections(float xL, float xR, float theta) {
  float hz = BAR_HALF_D + 2.0f;
  scLeftRoller[0]  = screenX(xL, -ROLLER_R, hz);
  scLeftRoller[1]  = screenY(xL, -ROLLER_R, hz);
  scRightRoller[0] = screenX(xR, -ROLLER_R - curH, hz);
  scRightRoller[1] = screenY(xR, -ROLLER_R - curH, hz);

  scRollerRimL[0]  = screenX(xL - ROLLER_R, -ROLLER_R, hz);
  scRollerRimL[1]  = screenY(xL - ROLLER_R, -ROLLER_R, hz);
  scRollerRimR[0]  = screenX(xL + ROLLER_R, -ROLLER_R, hz);
  scRollerRimR[1]  = screenY(xL + ROLLER_R, -ROLLER_R, hz);

  scStackTop[0]    = screenX(xR + 22, -curH, 0);
  scStackTop[1]    = screenY(xR + 22, -curH, 0);
  scStackBot[0]    = screenX(xR + 22, 0, 0);
  scStackBot[1]    = screenY(xR + 22, 0, 0);

  scPlateLabel[0]  = screenX(-PLATE_W * 0.34f, PLATE_H * 0.55f, PLATE_D * 0.52f);
  scPlateLabel[1]  = screenY(-PLATE_W * 0.34f, PLATE_H * 0.55f, PLATE_D * 0.52f);

  // Live Angle Arc anchored at left roller center (always updated for all stages)
  float arcR = min(62.0f, barL * 0.38f);
  scArcH[0] = screenX(xL + arcR + 14.0f, -ROLLER_R, hz + 1.0f);
  scArcH[1] = screenY(xL + arcR + 14.0f, -ROLLER_R, hz + 1.0f);
  for (int k = 0; k <= 16; k++) {
    float a = theta * k / 16.0f;
    scArcPts[k][0] = screenX(xL + cos(a) * arcR, -ROLLER_R - sin(a) * arcR, hz + 1.0f);
    scArcPts[k][1] = screenY(xL + cos(a) * arcR, -ROLLER_R - sin(a) * arcR, hz + 1.0f);
  }

  // Right-angle triangle ABC lifted above the sine bar in Slip Box stage
  float triLift = 112.0f;
  scTriA[0] = screenX(xL, -triLift, 0);
  scTriA[1] = screenY(xL, -triLift, 0);
  scTriC[0] = screenX(xR, -triLift, 0);
  scTriC[1] = screenY(xR, -triLift, 0);
  scTriB[0] = screenX(xR, -triLift - curH, 0);
  scTriB[1] = screenY(xR, -triLift - curH, 0);

  // Component top edge tracking lines
  float[] pL = new float[2];
  float[] pR = new float[2];
  float[] pC = new float[2];
  getCompTopWorld(0.0f, theta, pL);
  getCompTopWorld(1.0f, theta, pR);
  getCompTopWorld(dialU, theta, pC);

  scCompTopL[0]   = screenX(pL[0], pL[1], 14);
  scCompTopL[1]   = screenY(pL[0], pL[1], 14);
  scCompTopR[0]   = screenX(pR[0], pR[1], 14);
  scCompTopR[1]   = screenY(pR[0], pR[1], 14);
  scCompTopCur[0] = screenX(pC[0], pC[1], 14);
  scCompTopCur[1] = screenY(pC[0], pC[1], 14);

  scRefLineL[0]   = screenX(pL[0], refSurfaceY, 15);
  scRefLineL[1]   = screenY(pL[0], refSurfaceY, 15);
  scRefLineR[0]   = screenX(pR[0], refSurfaceY, 15);
  scRefLineR[1]   = screenY(pR[0], refSurfaceY, 15);

  scPlateLineL[0] = screenX(-PLATE_W * 0.49f, 0, PLATE_D * 0.51f);
  scPlateLineL[1] = screenY(-PLATE_W * 0.49f, 0, PLATE_D * 0.51f);
  scPlateLineR[0] = screenX(pC[0], 0, PLATE_D * 0.51f);
  scPlateLineR[1] = screenY(pC[0], 0, PLATE_D * 0.51f);
}

// -------------------- 2D HUD & CALLOUTS --------------------
void render2DHUD() {
  hint(DISABLE_DEPTH_TEST);
  camera();
  perspective();
  noLights();

  drawSceneAnnotations();
  drawTopBar();
  drawStatusToast();
  drawLeftPanel();
  drawRightControlsAndDial();
  drawBottomGaugeTray();

  hint(ENABLE_DEPTH_TEST);
}

void drawSceneAnnotations() {
  textAlign(CENTER, CENTER);
  textSize(12.5f * uiS);
  fill(242, 246, 250);
  text("SURFACE PLATE", scPlateLabel[0], scPlateLabel[1]);

  fill(88, 44, 18);
  textSize(11.5f * uiS);
  float boxTitleY = constrain(scBoxTitle[1], topBarH + 40 * uiS, height - trayH - 18 * uiS);
  text("SLIP GAUGE BOX", scBoxTitle[0], boxTitleY);

  // Always-visible live angle arc θ anchored right at left roller pivot!
  if (curH > 1.5f) {
    boolean matched = isComponentParallel();
    int arcCol = matched ? color(16, 158, 76) : color(220, 56, 28);

    // Subtle horizontal datum line from left roller
    stroke(40, 52, 68, 170);
    strokeWeight(1.5f);
    for (int d = 0; d < 6; d++) {
      float f0 = d / 6.0f;
      float f1 = (d + 0.55f) / 6.0f;
      line(lerp(scLeftRoller[0], scArcH[0], f0), lerp(scLeftRoller[1], scArcH[1], f0),
           lerp(scLeftRoller[0], scArcH[0], f1), lerp(scLeftRoller[1], scArcH[1], f1));
    }

    // Crisp curved angle arc
    stroke(arcCol);
    strokeWeight(2.5f * uiS);
    noFill();
    beginShape();
    for (int k = 0; k <= 16; k++) {
      vertex(scArcPts[k][0], scArcPts[k][1]);
    }
    endShape();

    // Angle readout badge placed neatly right outside arc midpoint
    float angLblX = scArcPts[8][0] + 34 * uiS;
    float angLblY = constrain(scArcPts[8][1] - 4 * uiS, topBarH + 42 * uiS, height - trayH - 22 * uiS);
    drawPillLabel("θ = " + nf(getBarAngleDeg(), 1, 2) + "°" + (matched ? " ✓" : ""), angLblX, angLblY, arcCol, color(255));
  }

  // Roller center distance L & diameter d
  if (stage == STAGE_OVERVIEW || stage == STAGE_SLIPBOX) {
    drawArrow2D(scLeftRoller[0], scLeftRoller[1], scRightRoller[0], scRightRoller[1], color(220, 36, 36), 2.3f);
    float mx = (scLeftRoller[0] + scRightRoller[0]) * 0.5f;
    float my = (scLeftRoller[1] + scRightRoller[1]) * 0.5f + 16 * uiS;
    drawPillLabel("L = " + int(barL) + " mm", mx, my, color(220, 36, 36), color(255));

    drawArrow2D(scRollerRimL[0], scRollerRimL[1], scRollerRimR[0], scRollerRimR[1], color(28, 76, 212), 1.8f);
    drawPillLabel("d = " + int(ROLLER_R * 2) + " mm", scLeftRoller[0], scLeftRoller[1] + 28 * uiS, color(28, 76, 212), color(255));
  }

  // Vertical height h arrow beside slip gauge stack
  if (curH > 2.0f) {
    drawArrow2D(scStackBot[0], scStackBot[1], scStackTop[0], scStackTop[1], color(20, 82, 206), 2.2f);
    float hy = constrain((scStackBot[1] + scStackTop[1]) * 0.5f, topBarH + 46 * uiS, height - trayH - 22 * uiS);
    drawPillLabel("h = " + nf(curH, 1, 2) + " mm", scStackTop[0] + 48 * uiS, hy, color(20, 82, 206), color(255));
  }

  // Right-angle triangle ABC & trigonometry formula in Slip Box stage
  if (stage == STAGE_SLIPBOX && curH > 4.0f) {
    stroke(34, 84, 215);
    strokeWeight(2.4f);
    line(scTriA[0], scTriA[1], scTriC[0], scTriC[1]);
    stroke(236, 98, 12);
    strokeWeight(2.8f);
    line(scTriA[0], scTriA[1], scTriB[0], scTriB[1]);
    line(scTriC[0], scTriC[1], scTriB[0], scTriB[1]);

    noFill();
    strokeWeight(1.8f);
    float sqS = 10 * uiS;
    line(scTriC[0] - sqS, scTriC[1], scTriC[0] - sqS, scTriC[1] - sqS);
    line(scTriC[0] - sqS, scTriC[1] - sqS, scTriC[0], scTriC[1] - sqS);

    textSize(12.5f * uiS);
    fill(32, 36, 44);
    text("A", scTriA[0] - 12 * uiS, scTriA[1] + 4 * uiS);
    text("C", scTriC[0] + 12 * uiS, scTriC[1] + 4 * uiS);
    text("B", scTriB[0] + 10 * uiS, scTriB[1] - 10 * uiS);

    float eqX = (scTriA[0] + scTriC[0]) * 0.5f;
    float eqY = constrain(scTriB[1] - 24 * uiS, topBarH + 46 * uiS, height - trayH - 30 * uiS);
    drawPillLabel("sin(θ) = BC/AB = h/L = " + nf(curH / barL, 1, 4), eqX, eqY, color(14, 114, 120), color(255));
  }

  // Component label
  if (stage >= STAGE_COMPONENT || compAnim > 0.05f) {
    fill(255);
    textSize(11.5f * uiS);
    text("Component", scCompLabel[0], scCompLabel[1]);
  }

  // Dial Gauge sweep highlight lines (with anti-clipping pill clamp!)
  if (stage == STAGE_DIAL) {
    boolean isParallel = isComponentParallel();
    stroke(34, 96, 252);
    strokeWeight(4.0f * uiS);
    line(scPlateLineL[0], scPlateLineL[1], scPlateLineR[0], scPlateLineR[1]);

    stroke(40, 40, 40, 110);
    strokeWeight(1.4f);
    for (int k = 0; k < 10; k++) {
      float f0 = k / 10.0f;
      float f1 = (k + 0.5f) / 10.0f;
      line(lerp(scRefLineL[0], scRefLineR[0], f0), lerp(scRefLineL[1], scRefLineR[1], f0),
           lerp(scRefLineL[0], scRefLineR[0], f1), lerp(scRefLineL[1], scRefLineR[1], f1));
    }

    stroke(isParallel ? color(18, 186, 84) : color(242, 102, 22));
    strokeWeight(3.6f * uiS);
    line(scCompTopL[0], scCompTopL[1], scCompTopCur[0], scCompTopCur[1]);

    String dTag = isParallel ? "DIAL GAUGE  0.00 mm ✓" : "DIAL: " + signedFmt(lastDialDisp) + " mm";
    float tagX = constrain(dialHeadScreenX, panelX + panelW + 76 * uiS, width - 210 * uiS);
    float tagY = constrain(dialHeadScreenY - 12 * uiS, topBarH + 48 * uiS, height - trayH - 24 * uiS);
    drawPillLabel(dTag, tagX, tagY, isParallel ? color(18, 148, 72) : color(218, 86, 18), color(255));
  }
}

void drawTopBar() {
  fill(20, 44, 58, 240);
  noStroke();
  rect(0, 0, width, topBarH);

  fill(12, 118, 124);
  rect(10 * uiS, 9 * uiS, 146 * uiS, topBarH - 18 * uiS, 8 * uiS);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(14 * uiS);
  text("SINE BAR 3D", 83 * uiS, topBarH * 0.5f);

  String[] tabLabels = { "1. SETUP", "2. SLIP BOX", "3. COMPONENT", "4. DIAL GAUGE" };
  for (int i = 0; i < 4; i++) {
    float[] b = stageBtns[i];
    boolean active = (stage == i);
    fill(active ? color(24, 158, 168) : color(38, 66, 84));
    stroke(active ? color(255, 255, 255, 190) : color(92, 124, 146, 120));
    strokeWeight(1.2f);
    rect(b[0], b[1], b[2], b[3], 8 * uiS);
    fill(255);
    textSize(11.2f * uiS);
    text(tabLabels[i], b[0] + b[2] * 0.5f, b[1] + b[3] * 0.5f);
  }

  fill(autoDemo ? color(218, 56, 46) : color(238, 142, 22));
  noStroke();
  rect(demoBtn[0], demoBtn[1], demoBtn[2], demoBtn[3], 8 * uiS);
  fill(255);
  textSize(11.6f * uiS);
  text(autoDemo ? "STOP DEMO" : "▶ AUTO DEMO", demoBtn[0] + demoBtn[2] * 0.5f, demoBtn[1] + demoBtn[3] * 0.5f);
}

void drawStatusToast() {
  float tw = min(width * 0.56f, 680 * uiS);
  float th = 26 * uiS;
  float tx = width * 0.5f - tw * 0.5f;
  float ty = topBarH + 6 * uiS;
  fill(18, 34, 46, 208);
  noStroke();
  rect(tx, ty, tw, th, 13 * uiS);
  fill(248, 244, 212);
  textAlign(CENTER, CENTER);
  textSize(10.6f * uiS);
  text(statusBanner, width * 0.5f, ty + th * 0.5f);
}

void drawLeftPanel() {
  fill(252, 250, 242, 232);
  stroke(46, 72, 88, 130);
  strokeWeight(1.2f);
  rect(panelX, panelY, panelW, panelH, 10 * uiS);

  float lx = panelX + 10 * uiS;
  float innerW = panelW - 20 * uiS;

  // Sine Bar Length Selector (100, 200, 250, 300)
  textAlign(LEFT, CENTER);
  fill(26, 46, 62);
  textSize(10.5f * uiS);
  text("Sine Bar Size (L mm):", lx, panelY + 13 * uiS);
  for (int i = 0; i < 4; i++) {
    float[] b = sizeBtns[i];
    boolean sel = (barSizeIdx == i);
    fill(sel ? color(16, 122, 132) : color(226, 232, 238));
    noStroke();
    rect(b[0], b[1], b[2], b[3], 5 * uiS);
    fill(sel ? 255 : 30);
    textAlign(CENTER, CENTER);
    textSize(10.8f * uiS);
    text(str(BAR_SIZES[i]), b[0] + b[2] * 0.5f, b[1] + b[3] * 0.5f);
  }

  // Component Target Angle Selector (15, 20, 25, 30 deg)
  textAlign(LEFT, CENTER);
  fill(26, 46, 62);
  textSize(10.5f * uiS);
  text("Component Angle (θ):", lx, panelY + 59 * uiS);
  for (int i = 0; i < 4; i++) {
    float[] b = angleBtns[i];
    boolean sel = (compAngleIdx == i);
    fill(sel ? color(22, 98, 178) : color(226, 232, 238));
    noStroke();
    rect(b[0], b[1], b[2], b[3], 5 * uiS);
    fill(sel ? 255 : 30);
    textAlign(CENTER, CENTER);
    textSize(10.8f * uiS);
    text(int(COMP_ANGLES[i]) + "°", b[0] + b[2] * 0.5f, b[1] + b[3] * 0.5f);
  }

  // --- Inner Card 1: Live Heights & Angle Readout ---
  float hReq = getRequiredHeight();
  float curAng = getBarAngleDeg();
  float diffH = hReq - curH;
  float angErr = curAng - targetAngleDeg;
  boolean parallel = isComponentParallel();

  float c1Y = panelY + 101 * uiS;
  float c1H = 84 * uiS;
  fill(242, 246, 248);
  stroke(166, 184, 196);
  strokeWeight(1.0f);
  rect(lx, c1Y, innerW, c1H, 7 * uiS);

  float tx = lx + 8 * uiS;
  textAlign(LEFT, CENTER);
  textSize(10.4f * uiS);
  fill(32, 48, 62);
  text("Stack h:  " + nf(curH, 1, 2) + " mm  (" + stackIndices.size() + " blk)", tx, c1Y + 13 * uiS);
  fill(abs(diffH) <= 0.15f ? color(18, 146, 68) : color(198, 76, 18));
  text("Req. h:   " + nf(hReq, 1, 2) + " mm  (Δ " + signedFmt(diffH) + ")", tx, c1Y + 30 * uiS);

  fill(parallel ? color(14, 142, 68) : color(206, 56, 24));
  textSize(11.3f * uiS);
  text("Angle θ = asin(h/L) = " + nf(curAng, 1, 2) + "°", tx, c1Y + 50 * uiS);

  fill(40, 62, 82);
  textSize(9.9f * uiS);
  text("Target: " + nf(targetAngleDeg, 1, 2) + "°  |  Err: " + signedFmt(angErr) + "°", tx, c1Y + 69 * uiS);

  // --- Inner Card 2: Exact Correct Slip Gauge Combination ---
  float c2Y = panelY + 193 * uiS;
  float c2H = 62 * uiS;
  fill(228, 246, 238);
  stroke(18, 134, 122, 160);
  strokeWeight(1.1f);
  rect(lx, c2Y, innerW, c2H, 7 * uiS);

  textAlign(CENTER, CENTER);
  fill(12, 92, 86);
  textSize(9.3f * uiS);
  text("CORRECT COMBINATION  (→ " + nf(targetComboAngleDeg, 1, 2) + "°)", panelX + panelW * 0.5f, c2Y + 12 * uiS);

  fill(18, 42, 52);
  drawWrappedCombo(comboShortStr, panelX + panelW * 0.5f, c2Y + 33 * uiS, c2Y + 26 * uiS, c2Y + 39 * uiS, innerW - 14 * uiS);

  fill(14, 108, 76);
  textSize(9.8f * uiS);
  text("= " + nf(targetComboSum, 1, 2) + " mm  (" + targetCombo.size() + (targetCombo.size() == 1 ? " block)" : " blocks)"), panelX + panelW * 0.5f, c2Y + 52 * uiS);

  // Status Pill
  float stY = panelY + 263 * uiS;
  fill(parallel ? color(20, 154, 74) : (curH < 0.01f ? color(96, 110, 126) : color(222, 114, 24)));
  noStroke();
  rect(lx, stY, innerW, 22 * uiS, 6 * uiS);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(10.3f * uiS);
  String stText = parallel ? "TUNED ✓  Dial = 0.00 mm" : (curH < 0.01f ? "PICK GAUGES OR AUTO TUNE" : (diffH > 0 ? "RAISE STACK ↑ (Add mm)" : "LOWER STACK ↓ (Auto Tune)"));
  text(stText, panelX + panelW * 0.5f, stY + 11 * uiS);

  // Prominent AUTO TUNE button
  int tuneBg = autoTuning ? color(228, 132, 18) : (parallel ? color(18, 146, 78) : color(10, 136, 128));
  drawSmallBtn(autoTuneBtn, autoTuning ? "TUNING..." : (parallel ? "✓ TUNED  (" + nf(targetComboAngleDeg, 1, 2) + "°)" : "AUTO TUNE  (→ " + nf(targetComboAngleDeg, 1, 2) + "°)"), tuneBg);

  // UNDO & CLEAR buttons
  drawSmallBtn(undoBtn,  "UNDO",  color(196, 86, 36));
  drawSmallBtn(clearBtn, "CLEAR", color(102, 112, 126));
}

void drawWrappedCombo(String s, float cx, float cySingle, float cy1, float cy2, float maxW) {
  textSize(10.6f * uiS);
  if (textWidth(s) <= maxW) {
    text(s, cx, cySingle);
    return;
  }
  String[] parts = split(s, " + ");
  int mid = parts.length / 2;
  String line1 = "";
  String line2 = "+ ";
  for (int i = 0; i < parts.length; i++) {
    if (i < mid) {
      if (i > 0) line1 += " + ";
      line1 += parts[i];
    } else {
      if (i > mid) line2 += " + ";
      line2 += parts[i];
    }
  }
  textSize(9.8f * uiS);
  text(line1, cx, cy1);
  text(line2, cx, cy2);
}

void drawRightControlsAndDial() {
  drawSmallBtn(camIsoBtn,   "ISO",   color(38, 66, 86));
  drawSmallBtn(camFrontBtn, "FRONT", color(38, 66, 86));
  drawSmallBtn(camPlusBtn,  "+",     color(28, 108, 132));
  drawSmallBtn(camMinusBtn, "-",     color(28, 108, 132));
  drawSmallBtn(camResetBtn, "RST",   color(98, 108, 120));

  if (stage == STAGE_DIAL) {
    float dr = min(66.0f * uiS, (width * 0.096f));
    float cx = width - dr - 18 * uiS;
    float cy = camIsoBtn[1] + camIsoBtn[3] + dr + 30 * uiS;

    fill(252, 250, 242, 236);
    stroke(46, 72, 88, 140);
    strokeWeight(1.2f);
    rect(cx - dr - 12 * uiS, cy - dr - 24 * uiS, (dr + 12 * uiS) * 2, (dr + 24 * uiS) * 2 + 24 * uiS, 12 * uiS);

    fill(20, 44, 62);
    textAlign(CENTER, CENTER);
    textSize(10.8f * uiS);
    text("DIAL INDICATOR (0.01 mm)", cx, cy - dr - 11 * uiS);

    fill(30, 34, 42);
    noStroke();
    ellipse(cx, cy, (dr + 5 * uiS) * 2, (dr + 5 * uiS) * 2);
    fill(255);
    ellipse(cx, cy, dr * 2, dr * 2);
    fill(252, 234, 24);
    ellipse(cx, cy, dr * 1.18f, dr * 1.18f);

    for (int i = 0; i < 100; i++) {
      float a = -HALF_PI + TWO_PI * i / 100.0f;
      boolean major = (i % 10 == 0);
      boolean med = (i % 5 == 0);
      float r0 = major ? dr * 0.72f : (med ? dr * 0.80f : dr * 0.87f);
      float r1 = dr * 0.95f;
      stroke(20, 20, 24);
      strokeWeight(major ? 1.8f : 0.9f);
      line(cx + cos(a) * r0, cy + sin(a) * r0, cx + cos(a) * r1, cy + sin(a) * r1);
      if (major) {
        fill(24, 28, 34);
        textSize(8.6f * uiS);
        text(str(i), cx + cos(a) * (dr * 0.58f), cy + sin(a) * (dr * 0.58f));
      }
    }

    float sx = cx + dr * 0.24f;
    float sy = cy + dr * 0.08f;
    float sr = dr * 0.22f;
    fill(255);
    stroke(60);
    strokeWeight(1.0f);
    ellipse(sx, sy, sr * 2, sr * 2);
    float subAng = -HALF_PI + (lastDialDisp / 10.0f) * TWO_PI;
    stroke(200, 32, 32);
    strokeWeight(1.4f);
    line(sx, sy, sx + cos(subAng) * (sr * 0.8f), sy + sin(subAng) * (sr * 0.8f));

    float mainAng = -HALF_PI + (lastDialDisp / 1.0f) * TWO_PI;
    stroke(16, 20, 26);
    strokeWeight(2.6f * uiS);
    line(cx - cos(mainAng) * dr * 0.16f, cy - sin(mainAng) * dr * 0.16f,
         cx + cos(mainAng) * dr * 0.84f, cy + sin(mainAng) * dr * 0.84f);
    fill(210, 40, 34);
    noStroke();
    ellipse(cx, cy, 7 * uiS, 7 * uiS);

    boolean isP = isComponentParallel();
    fill(isP ? color(18, 146, 68) : color(208, 72, 18));
    textSize(12.2f * uiS);
    text((isP ? "0.00 mm  ✓" : signedFmt(lastDialDisp) + " mm"), cx, cy + dr + 16 * uiS);
    fill(22, 68, 128);
    textSize(10.6f * uiS);
    text("θ = " + nf(getBarAngleDeg(), 1, 2) + "°  (Set " + nf(targetAngleDeg, 1, 2) + "°)", cx, cy + dr + 32 * uiS);
  }
}

void drawBottomGaugeTray() {
  float trayY = height - trayH;
  fill(26, 42, 54, 240);
  noStroke();
  rect(0, trayY, width, trayH);

  fill(228, 238, 244);
  textAlign(LEFT, CENTER);
  textSize(10.4f * uiS);
  text("SLIP GAUGE BOX  (Gold border = needed block  |  Green = matched  |  Red = excess)", 12 * uiS, trayY + 12 * uiS);

  textAlign(RIGHT, CENTER);
  fill(isComponentParallel() ? color(116, 238, 176) : color(252, 214, 120));
  text("Stack: " + nf(getSeatedHeight(), 1, 2) + " mm  |  θ = " + nf(getBarAngleDeg(), 1, 2) + "°  (Req: " + nf(targetAngleDeg, 1, 2) + "°)", width - 12 * uiS, trayY + 12 * uiS);

  for (int i = 0; i < blocks.size(); i++) {
    GaugeBlock g = blocks.get(i);
    boolean isRec = inTargetCombo[i];

    if (g.flying) {
      fill(26, 174, 224);
      stroke(255);
      strokeWeight(1.8f);
    } else if (g.used && isRec) {
      fill(44, 138, 96);
      stroke(152, 242, 200);
      strokeWeight(1.4f);
    } else if (g.used && !isRec) {
      fill(192, 74, 46);
      stroke(255, 198, 178);
      strokeWeight(1.5f);
    } else if (!g.used && isRec) {
      fill(252, 236, 176);
      stroke(242, 174, 18);
      strokeWeight(2.3f);
    } else {
      fill(g.thick < 0.99f ? color(226, 214, 184) : color(214, 222, 232));
      stroke(72, 86, 102);
      strokeWeight(0.9f);
    }
    rect(g.btnX, g.btnY, g.btnW, g.btnH, 5 * uiS);

    fill((g.used || g.flying) ? 255 : 22);
    textAlign(CENTER, CENTER);
    textSize(10.8f * uiS);
    text(g.lbl, g.btnX + g.btnW * 0.5f, g.btnY + g.btnH * 0.5f);
  }
}

void drawSmallBtn(float[] b, String lbl, int bgCol) {
  fill(bgCol);
  noStroke();
  rect(b[0], b[1], b[2], b[3], 6 * uiS);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(10.6f * uiS);
  text(lbl, b[0] + b[2] * 0.5f, b[1] + b[3] * 0.5f);
}

void drawArrow2D(float x1, float y1, float x2, float y2, int col, float sw) {
  float d = dist(x1, y1, x2, y2);
  if (d < 4) return;
  stroke(col);
  strokeWeight(sw);
  line(x1, y1, x2, y2);
  float ang = atan2(y2 - y1, x2 - x1);
  float ah = 7.5f * uiS;
  fill(col);
  noStroke();
  triangle(x2, y2,
           x2 - cos(ang - 0.45f) * ah, y2 - sin(ang - 0.45f) * ah,
           x2 - cos(ang + 0.45f) * ah, y2 - sin(ang + 0.45f) * ah);
  triangle(x1, y1,
           x1 + cos(ang - 0.45f) * ah, y1 + sin(ang - 0.45f) * ah,
           x1 + cos(ang + 0.45f) * ah, y1 + sin(ang + 0.45f) * ah);
}

void drawPillLabel(String txt, float cx, float cy, int bg, int fg) {
  textSize(10.8f * uiS);
  float tw = textWidth(txt) + 14 * uiS;
  float th = 20 * uiS;
  fill(bg, 232);
  noStroke();
  rect(cx - tw * 0.5f, cy - th * 0.5f, tw, th, 9 * uiS);
  fill(fg);
  textAlign(CENTER, CENTER);
  text(txt, cx, cy);
}

boolean isComponentParallel() {
  return abs(getBarAngleDeg() - targetAngleDeg) <= 0.05f;
}

String signedFmt(float v) {
  if (abs(v) < 0.004f) return "0.00";
  return (v > 0 ? "+" : "") + nf(v, 1, 2);
}

// -------------------- LAYOUT & HIT TESTING --------------------
void updateLayout() {
  lastW = width;
  lastH = height;
  uiS = constrain(height / 720.0f, 0.72f, 1.40f);
  topBarH = 56 * uiS;
  trayH   = 98 * uiS;

  float tabW = constrain((width - 360 * uiS) / 4.0f, 84 * uiS, 146 * uiS);
  float tabGap = 6 * uiS;
  float totalTabsW = tabW * 4 + tabGap * 3;
  float startX = max(166 * uiS, width * 0.5f - totalTabsW * 0.5f);
  for (int i = 0; i < 4; i++) {
    stageBtns[i][0] = startX + i * (tabW + tabGap);
    stageBtns[i][1] = 9 * uiS;
    stageBtns[i][2] = tabW;
    stageBtns[i][3] = topBarH - 18 * uiS;
  }
  demoBtn[2] = 114 * uiS;
  demoBtn[3] = topBarH - 18 * uiS;
  demoBtn[0] = width - demoBtn[2] - 10 * uiS;
  demoBtn[1] = 9 * uiS;

  // Left panel sized cleanly for telemetry + exact slip gauge combo + AUTO TUNE button
  panelX = 10 * uiS;
  panelY = topBarH + 8 * uiS;
  panelW = min(272 * uiS, width * 0.275f);
  panelH = 358 * uiS;

  float lx = panelX + 10 * uiS;
  float innerW = panelW - 20 * uiS;
  float bw4 = (innerW - 9 * uiS) / 4.0f;
  float bh  = 23 * uiS;

  for (int i = 0; i < 4; i++) {
    sizeBtns[i][0] = lx + i * (bw4 + 3 * uiS);
    sizeBtns[i][1] = panelY + 24 * uiS;
    sizeBtns[i][2] = bw4;
    sizeBtns[i][3] = bh;

    angleBtns[i][0] = lx + i * (bw4 + 3 * uiS);
    angleBtns[i][1] = panelY + 70 * uiS;
    angleBtns[i][2] = bw4;
    angleBtns[i][3] = bh;
  }

  autoTuneBtn[0] = lx;
  autoTuneBtn[1] = panelY + 292 * uiS;
  autoTuneBtn[2] = innerW;
  autoTuneBtn[3] = 30 * uiS;

  float bw2 = (innerW - 6 * uiS) * 0.5f;
  float subY = panelY + 328 * uiS;
  undoBtn[0]  = lx;             undoBtn[1]  = subY; undoBtn[2]  = bw2; undoBtn[3]  = 22 * uiS;
  clearBtn[0] = lx + bw2 + 6*uiS; clearBtn[1] = subY; clearBtn[2] = bw2; clearBtn[3] = 22 * uiS;

  // Right camera control row
  float cw = 42 * uiS;
  float ch = 26 * uiS;
  float cGap = 4 * uiS;
  float cy = topBarH + 10 * uiS;
  float rxEnd = width - 10 * uiS;
  camResetBtn[0] = rxEnd - cw;                     camResetBtn[1] = cy; camResetBtn[2] = cw;       camResetBtn[3] = ch;
  camMinusBtn[0] = camResetBtn[0] - 32*uiS - cGap; camMinusBtn[1] = cy; camMinusBtn[2] = 32*uiS;   camMinusBtn[3] = ch;
  camPlusBtn[0]  = camMinusBtn[0] - 32*uiS - cGap; camPlusBtn[1]  = cy; camPlusBtn[2]  = 32*uiS;   camPlusBtn[3]  = ch;
  camFrontBtn[0] = camPlusBtn[0]  - 50*uiS - cGap; camFrontBtn[1] = cy; camFrontBtn[2] = 50*uiS;   camFrontBtn[3] = ch;
  camIsoBtn[0]   = camFrontBtn[0] - 38*uiS - cGap; camIsoBtn[1]   = cy; camIsoBtn[2]   = 38*uiS;   camIsoBtn[3]   = ch;

  // Bottom tray: 24 slip gauge chips in 2 balanced rows (12 top + 12 bottom)
  float trayY = height - trayH;
  float gGap = 4 * uiS;
  float chipH = 29 * uiS;
  float row1Y = trayY + 25 * uiS;
  float row2Y = row1Y + chipH + 5 * uiS;
  float chipW = (width - 20 * uiS - gGap * 11) / 12.0f;

  for (int i = 0; i < blocks.size(); i++) {
    GaugeBlock g = blocks.get(i);
    int row = i / 12;
    int col = i % 12;
    g.btnX = 10 * uiS + col * (chipW + gGap);
    g.btnY = (row == 0) ? row1Y : row2Y;
    g.btnW = chipW;
    g.btnH = chipH;
  }
}

boolean inRect(float px, float py, float[] r) {
  return (px >= r[0] && px <= r[0] + r[2] && py >= r[1] && py <= r[1] + r[3]);
}

boolean isUIHit(float px, float py) {
  if (py <= topBarH || py >= height - trayH) return true;
  if (px >= panelX && px <= panelX + panelW && py >= panelY && py <= panelY + panelH) return true;
  if (inRect(px, py, camIsoBtn) || inRect(px, py, camFrontBtn) ||
      inRect(px, py, camPlusBtn) || inRect(px, py, camMinusBtn) || inRect(px, py, camResetBtn)) return true;
  return false;
}

void setCameraPreset(boolean iso) {
  setCameraPreset(iso, curH);
}

void setCameraPreset(boolean iso, float refH) {
  float extraH = max(0.0f, refH - 80.0f);
  if (iso) {
    targetYaw   = 0.25f;
    targetPitch = -0.30f;
    targetDist  = max(520.0f, barL * 1.45f + 265.0f + extraH * 1.30f);
    tgtTargetX  = 64.0f;
    tgtTargetY  = -64.0f - extraH * 0.40f;
    tgtTargetZ  = 0.0f;
  } else {
    targetYaw   = 0.0f;
    targetPitch = -0.04f;
    targetDist  = max(440.0f, barL * 1.40f + 185.0f + extraH * 1.35f);
    tgtTargetX  = 0.0f;
    tgtTargetY  = -70.0f - extraH * 0.42f;
    tgtTargetZ  = 0.0f;
  }
}

void clearStackImmediate() {
  autoTuning = false;
  stackIndices.clear();
  pendingOps.clear();
  activeFly = null;
  rollerLift = 0;
  for (int i = 0; i < blocks.size(); i++) {
    GaugeBlock g = blocks.get(i);
    g.used = false;
    g.flying = false;
  }
}

void queueToggleBlock(int idx) {
  autoDemo = false;
  autoTuning = false;
  GaugeBlock g = blocks.get(idx);
  if (g.flying) return;
  if (!g.used) {
    for (int i = 0; i < pendingOps.size(); i++) {
      if (pendingOps.get(i).blockIdx == idx) return;
    }
    pendingOps.add(new PendingOp(idx, false));
    statusBanner = "Selecting " + g.lbl + " mm slip gauge from wooden box...";
    if (stage == STAGE_OVERVIEW) stage = STAGE_SLIPBOX;
  } else {
    if (stackIndices.size() > 0 && stackIndices.get(stackIndices.size() - 1) == idx) {
      pendingOps.add(new PendingOp(idx, true));
      statusBanner = "Returning " + g.lbl + " mm slip gauge back to wooden box slot...";
    } else {
      statusBanner = "Tap top block (or UNDO / AUTO TUNE) to un-wring from stack";
    }
  }
}

// -------------------- TOUCH / MOUSE INTERACTION --------------------
void mousePressed() {
  downX = mouseX;
  downY = mouseY;
  prevMX = mouseX;
  prevMY = mouseY;
  dragDist = 0;
  downOnUI = isUIHit(mouseX, mouseY);
}

void mouseDragged() {
  float dx = mouseX - prevMX;
  float dy = mouseY - prevMY;
  dragDist += sqrt(dx * dx + dy * dy);
  if (!downOnUI && dragDist > 10) {
    targetYaw -= dx * 0.0065f;
    targetPitch = constrain(targetPitch - dy * 0.0055f, -1.25f, 0.06f);
  }
  prevMX = mouseX;
  prevMY = mouseY;
}

void mouseReleased() {
  if (dragDist < 16) {
    handleTap(downX, downY);
  }
}

void handleTap(float px, float py) {
  // 1. Top Stage Tabs
  for (int i = 0; i < 4; i++) {
    if (inRect(px, py, stageBtns[i])) {
      autoDemo = false;
      stage = i;
      if (stage == STAGE_OVERVIEW) {
        statusBanner = "Sine bar L = " + int(barL) + " mm  |  Correct set: " + comboShortStr + " = " + nf(targetComboSum, 1, 2) + " mm";
        setCameraPreset(true);
      } else if (stage == STAGE_SLIPBOX) {
        statusBanner = "Pick gold-bordered blocks: " + comboShortStr + " = " + nf(targetComboSum, 1, 2) + " mm (or AUTO TUNE)";
        setCameraPreset(true);
      } else if (stage == STAGE_COMPONENT) {
        compPlaced = true;
        statusBanner = "Component seated! Target θ = " + nf(targetAngleDeg, 1, 2) + "°  |  Current θ = " + nf(getBarAngleDeg(), 1, 2) + "°";
      } else if (stage == STAGE_DIAL) {
        compPlaced = true;
        compAnim = 1.0f;
        dialSweeping = true;
        setCameraPreset(targetYaw > 0.1f, max(curH, getRequiredHeight()));
        statusBanner = isComponentParallel()
          ? "PARALLEL ✓  Dial reads 0.00 mm  |  θ = " + nf(getBarAngleDeg(), 1, 2) + "°"
          : "Dial detects tilt! Tap AUTO TUNE to apply " + comboShortStr + " = " + nf(targetComboSum, 1, 2) + " mm";
      }
      return;
    }
  }

  // 2. AUTO DEMO button
  if (inRect(px, py, demoBtn)) {
    if (autoDemo) {
      autoDemo = false;
      statusBanner = "Auto demo paused — take manual control anytime";
    } else {
      autoDemo = true;
      autoTuning = false;
      demoPhase = 0;
      demoTimer = 0;
      compPlaced = false;
      compAnim = 0;
      clearStackImmediate();
      refreshTargetCombo();
      setCameraPreset(true, 0);
    }
    return;
  }

  // 3. Camera control buttons
  if (inRect(px, py, camIsoBtn))   { setCameraPreset(true); return; }
  if (inRect(px, py, camFrontBtn)) { setCameraPreset(false); return; }
  if (inRect(px, py, camPlusBtn))  { targetDist = max(250.0f, targetDist - 60.0f); return; }
  if (inRect(px, py, camMinusBtn)) { targetDist = min(1180.0f, targetDist + 60.0f); return; }
  if (inRect(px, py, camResetBtn)) { setCameraPreset(true); return; }

  // 4. Left panel Sine Bar Size buttons
  for (int i = 0; i < 4; i++) {
    if (inRect(px, py, sizeBtns[i])) {
      autoDemo = false;
      barSizeIdx = i;
      barL = BAR_SIZES[i];
      clearStackImmediate();
      refreshTargetCombo();
      statusBanner = "L = " + int(barL) + " mm  |  Correct set: " + comboShortStr + " = " + nf(targetComboSum, 1, 2) + " mm  (θ = " + nf(targetComboAngleDeg, 1, 2) + "°)";
      setCameraPreset(targetYaw > 0.1f, getRequiredHeight());
      return;
    }
  }

  // 5. Left panel Target Component Angle buttons
  for (int i = 0; i < 4; i++) {
    if (inRect(px, py, angleBtns[i])) {
      autoDemo = false;
      compAngleIdx = i;
      targetAngleDeg = COMP_ANGLES[i];
      refreshTargetCombo();
      statusBanner = "Target θ = " + nf(targetAngleDeg, 1, 2) + "°  |  Correct set: " + comboShortStr + " = " + nf(targetComboSum, 1, 2) + " mm";
      return;
    }
  }

  // 6. AUTO TUNE, UNDO, CLEAR buttons
  if (inRect(px, py, autoTuneBtn)) {
    startAutoTune();
    return;
  }
  if (inRect(px, py, undoBtn)) {
    autoDemo = false;
    autoTuning = false;
    if (stackIndices.size() > 0 && pendingOps.size() == 0 && activeFly == null) {
      int topIdx = stackIndices.get(stackIndices.size() - 1);
      pendingOps.add(new PendingOp(topIdx, true));
      statusBanner = "Returning top slip gauge (" + blocks.get(topIdx).lbl + " mm) to box...";
    }
    return;
  }
  if (inRect(px, py, clearBtn)) {
    autoDemo = false;
    clearStackImmediate();
    statusBanner = "Stack cleared — pick gold blocks (" + comboShortStr + ") or tap AUTO TUNE";
    setCameraPreset(targetYaw > 0.1f, 0);
    return;
  }

  // 7. Bottom Slip Gauge Tray buttons
  for (int i = 0; i < blocks.size(); i++) {
    GaugeBlock g = blocks.get(i);
    if (px >= g.btnX && px <= g.btnX + g.btnW && py >= g.btnY && py <= g.btnY + g.btnH) {
      queueToggleBlock(i);
      return;
    }
  }

  // 8. Direct 3D Tap on top stacked slip gauge -> remove back to box
  if (stackIndices.size() > 0) {
    int topIdx = stackIndices.get(stackIndices.size() - 1);
    GaugeBlock topG = blocks.get(topIdx);
    if (dist(px, py, topG.scStackX, topG.scStackY) < 28 * uiS) {
      queueToggleBlock(topIdx);
      return;
    }
  }

  // 9. Direct 3D Tap on a slip gauge block inside the open wooden box
  int bestIdx = -1;
  float bestD = 26 * uiS;
  for (int i = 0; i < blocks.size(); i++) {
    GaugeBlock g = blocks.get(i);
    if (!g.used && !g.flying) {
      float d = dist(px, py, g.scX, g.scY);
      if (d < bestD) {
        bestD = d;
        bestIdx = i;
      }
    }
  }
  if (bestIdx >= 0) {
    queueToggleBlock(bestIdx);
  }
}

// -------------------- EASING UTILITIES --------------------
float easeOutCubic(float x) {
  x = constrain(x, 0, 1);
  return 1.0f - pow(1.0f - x, 3);
}

float easeInOutCubic(float x) {
  x = constrain(x, 0, 1);
  return (x < 0.5f) ? 4 * x * x * x : 1.0f - pow(-2 * x + 2, 3) * 0.5f;
}

float smoothStep(float edge0, float edge1, float x) {
  float t = constrain((x - edge0) / (edge1 - edge0), 0.0f, 1.0f);
  return t * t * (3.0f - 2.0f * t);
}
