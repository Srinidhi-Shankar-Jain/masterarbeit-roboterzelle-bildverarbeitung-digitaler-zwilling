// ============================================================
// PLC_PRG DECLARATION
// ============================================================

PROGRAM PLC_PRG

VAR
    // =====================================================
    // ORIGINAL PILZ / CODESYS TEMPLATE
    // =====================================================

    depictorData : DepictorData;
    debugTon : TON;
    xInit : BOOL;

    aIsAxisNotExist :
        ARRAY [1..GVL.c_iNumMaximalSupportetAxis] OF BOOL;

    iCounter : INT;
    iNumOFAxes : INT;

    mc_ReadKinTransform : MC_ReadKinTransform;
    trafo : TRAFO.MC_KIN_REF_SM3;

    calculateAcceleration : CalculateAcceleration;
    calculateVelocity : CalculateVelocity;
    calculateJerk : CalculateJerk;
    visuComputations : VisuComputations;


    // =====================================================
    // ABSOLUTE ROBOT POSITIONS
    // =====================================================

    // Waiting/station position
    stationedPos : SMC_POS_REF;

    // Dynamic camera-based target
    pickAbovePos : SMC_POS_REF;

    // Fixed placement target
    placeAbovePos : SMC_POS_REF;

    // Current MLA command target
    activeTarget : SMC_POS_REF;


    // =====================================================
    // RELATIVE MOTION
    // =====================================================

    activeDistance : SMC_POS_REF;


    // Python pick-above Z = 142
    // Physical pick ≈ 125
    PickDownDistance : LREAL := 31.0;


    // Place-above Z = 180
    // Place-down Z = 102
    PlaceDownDistance : LREAL := 90.0;


    // =====================================================
    // THREE PLACEMENT ITERATIONS
    // =====================================================

    IterationIndex : INT := 0;

    TotalIterations : INT := 3;


    BasePlaceX : LREAL := 259.51;

    BasePlaceY : LREAL := 90.57;

    PlacePitchY : LREAL := 50.0;

    CurrentPlaceY : LREAL := 90.57;


    // =====================================================
    // MOTION FUNCTION BLOCKS
    // =====================================================

    mla : MC_MoveLinearAbsolute;

    mlr : MC_MoveLinearRelative;

    groupStop : MC_GroupStop;


    // =====================================================
    // CUSTOM DEPICTOR TWIN - ACTUAL JOINT READBACK
    // =====================================================

    mc_ReadAxisActual : MC_GroupReadActualPosition;


    // =====================================================
    // LIVE ACTUAL TCP READBACK FOR COLLISION MONITORING
    // =====================================================

    mc_ReadTCPActual : MC_GroupReadActualPosition;


    xMLAExecute : BOOL := FALSE;
    xMLAActive : BOOL := FALSE;


    xMLRExecute : BOOL := FALSE;
    xMLRActive : BOOL := FALSE;


    xGroupStopExecute : BOOL := FALSE;


    lastMLAErrorID : SMC_ERROR;

    lastMLRErrorID : SMC_ERROR;

    lastStopErrorID : SMC_ERROR;


    // =====================================================
    // PHYSICAL OUTPUTS
    // =====================================================

    // Conveyor relay DO4
    Conveyor_DO4 AT %QX48.4 : BOOL;


    // Magnetic gripper DO6
    Magnet_DO6 AT %QX48.6 : BOOL;


    // =====================================================
    // WATCH COMMANDS
    // =====================================================

    xStartTask : BOOL := FALSE;

    // Software-controlled group stop
    xStopTask : BOOL := FALSE;

    // Stop + reset complete process state
    xResetTask : BOOL := FALSE;


    xResetPending : BOOL := FALSE;


    // =====================================================
    // PROCESS STATUS
    // =====================================================

    taskState : INT := 0;


    xTaskRunning : BOOL := FALSE;

    xTaskFinished : BOOL := FALSE;

    xTaskError : BOOL := FALSE;


    // =====================================================
    // CONVEYOR / CAMERA PROCESS
    // =====================================================

    // Internal conveyor command
    xConveyorRunCmd : BOOL := FALSE;


    // Conveyor is feeding/searching
    xFeedActive : BOOL := FALSE;


    // Moving-object detection has been consumed
    xObjectDetected : BOOL := FALSE;


    // Stationary pose has arrived and may be used
    xObjectReady : BOOL := FALSE;


    // =====================================================
    // TIMERS
    // =====================================================

    // Conveyor already OFF.
    // Wait before CAPTURE_POSE request.
    tObjectSettle : TON;


    // Magnet gripping delay
    tMagnetGrip : TON;


    // 1 second at place-down before unlocking
    tBeforeReleaseDelay : TON;


    // Magnet release settling
    tMagnetRelease : TON;


    // =====================================================
    // TIMER ENABLES
    // =====================================================

    xObjectSettleTimer : BOOL := FALSE;

    xMagnetGripTimer : BOOL := FALSE;

    xBeforeReleaseDelayTimer : BOOL := FALSE;

    xMagnetReleaseTimer : BOOL := FALSE;

END_VAR

// ============================================================
// PLC_PRG IMPLEMENTATION
// ============================================================

// =========================================================
// INITIALIZATION
// =========================================================

IF NOT xInit THEN

    debugTon(
        IN := TRUE,
        PT := T#8MS
    );


    IF debugTon.Q THEN

        mc_ReadKinTransform(
            AxisGroup := AxisGroup,
            Enable := TRUE,
            KinTransform => trafo
        );

    END_IF


    IF mc_ReadKinTransform.Valid THEN

        iNumOFAxes :=
            TO_INT(
                trafo.NumAxes
            );


        FOR iCounter :=
            (iNumOFAxes + 1)
            TO
            GVL.c_iNumMaximalSupportetAxis
        DO

            aIsAxisNotExist[iCounter] :=
                TRUE;

        END_FOR


        // =================================================
        // STATION POSITION
        // =================================================

        stationedPos.c.X := 369.0;
        stationedPos.c.Y := -50.0;
        stationedPos.c.Z := 140.0;

        stationedPos.c.A := 148.0;
        stationedPos.c.B := 178.0;
        stationedPos.c.C := -106.0;


        // =================================================
        // PLACE ABOVE
        // =================================================

        placeAbovePos.c.X :=
            BasePlaceX;

        placeAbovePos.c.Y :=
            BasePlaceY;

        placeAbovePos.c.Z :=
            180.0;


        placeAbovePos.c.A :=
            148.0;

        placeAbovePos.c.B :=
            178.0;

        // Place orientation is fixed.
        placeAbovePos.c.C :=
            -129.0;


        // =================================================
        // INITIAL OUTPUTS / PROCESS
        // =================================================

        Conveyor_DO4 := FALSE;
        Magnet_DO6 := FALSE;


        xConveyorRunCmd := FALSE;

        xFeedActive := FALSE;

        xObjectDetected := FALSE;
        xObjectReady := FALSE;


        IterationIndex := 0;

        CurrentPlaceY :=
            BasePlaceY;


        // =================================================
        // CLEAR VISION HANDSHAKE
        // =================================================

        GVL_Vision.xObjectDetected :=
            FALSE;

        GVL_Vision.xPoseValid :=
            FALSE;

        GVL_Vision.xRequestPoseCapture :=
            FALSE;

        GVL_Vision.xRequestROICheck :=
            FALSE;

        GVL_Vision.xROIClear :=
            FALSE;


        taskState := 0;

        xInit := TRUE;

    END_IF


ELSE

    // =====================================================
    // ORIGINAL ROBOT TEMPLATE CYCLIC CALLS
    // =====================================================

    GVL.g_robot(
        robotState :=
            GVL.g_robotState
    );


    GVL.g_robotState(
        Robot :=
            GVL.g_robot
    );


    calculateAcceleration();
    calculateVelocity();
    calculateJerk();


    depictorData(
        trafo := trafo
    );


    visuComputations(
        robot :=
            GVL.g_robot,

        robotState :=
            GVL.g_robotState
    );


    // =====================================================
    // CUSTOM DEPICTOR TWIN - ACTUAL JOINT READBACK
    //
    // Actual robot joint positions -> custom Depictor twin
    //
    // READ ONLY:
    // This does NOT command robot motion.
    // =====================================================

    mc_ReadAxisActual(
        AxisGroup := AxisGroup,
        Enable := TRUE,
        CoordSystem := SMC_COORD_SYSTEM.ACS
    );

    IF mc_ReadAxisActual.Valid THEN

        GVL_Depictor.lrA1 :=
            mc_ReadAxisActual.Position.a.a0;

        GVL_Depictor.lrA2 :=
            mc_ReadAxisActual.Position.a.a1;

        GVL_Depictor.lrA3 :=
            mc_ReadAxisActual.Position.a.a2;

        GVL_Depictor.lrA4 :=
            mc_ReadAxisActual.Position.a.a3;

        GVL_Depictor.lrA5 :=
            mc_ReadAxisActual.Position.a.a4;

        GVL_Depictor.lrA6 :=
            mc_ReadAxisActual.Position.a.a5;

    END_IF;


    // =====================================================
    // LIVE ACTUAL TCP READBACK
    //
    // Current TCP Cartesian position in MCS.
    //
    // READ ONLY:
    // This does NOT command or stop robot motion.
    // =====================================================

    mc_ReadTCPActual(
        AxisGroup := AxisGroup,
        Enable := TRUE,
        CoordSystem := SMC_COORD_SYSTEM.MCS
    );


    GVL_Vision.xActualTCPValid :=
        mc_ReadTCPActual.Valid;


    IF mc_ReadTCPActual.Valid THEN

        GVL_Vision.rActualTCPX :=
            mc_ReadTCPActual.Position.c.X;

        GVL_Vision.rActualTCPY :=
            mc_ReadTCPActual.Position.c.Y;

        GVL_Vision.rActualTCPZ :=
            mc_ReadTCPActual.Position.c.Z;


        // =================================================
        // TABLE COLLISION WARNING
        //
        // Approximate table footprint:
        // X = -750 ... +750 mm
        // Y = -750 ... +750 mm
        // Calibrated TCP warning threshold: Z <= 50 mm
        //
        // TRUE when the TCP is at/below the calibrated Z threshold
        // while remaining over the table footprint.
        // =================================================

        GVL_Vision.xCollisionTable :=
            (GVL_Vision.rActualTCPX >= -750.0)
            AND
            (GVL_Vision.rActualTCPX <= 750.0)
            AND
            (GVL_Vision.rActualTCPY >= -750.0)
            AND
            (GVL_Vision.rActualTCPY <= 750.0)
            AND
            (GVL_Vision.rActualTCPZ <= 50.0);


        // =================================================
        // CONVEYOR COLLISION WARNING
        //
        // Approximate conveyor volume:
        // X = -725 ... +725 mm
        // Y = -518 ... -263 mm
        // Calibrated live TCP Z = 0 ... 130 mm
        // =================================================

        GVL_Vision.xCollisionConveyor :=
            (GVL_Vision.rActualTCPX >= -725.0)
            AND
            (GVL_Vision.rActualTCPX <= 725.0)
            AND
            (GVL_Vision.rActualTCPY >= -518.0)
            AND
            (GVL_Vision.rActualTCPY <= -263.0)
            AND
            (GVL_Vision.rActualTCPZ >= 0.0)
            AND
            (GVL_Vision.rActualTCPZ <= 130.0);


        // =================================================
        // CAMERA SUPPORT ROD COLLISION WARNING
        //
        // Measured approximate rod centre:
        // X = +617.5 mm
        // Y = -283 mm
        //
        // Approximate rod cross-section used here:
        // 20 mm x 20 mm
        //
        // X = 607.5 ... 627.5 mm
        // Y = -293 ... -273 mm
        // Z = 0 ... 1450 mm
        // =================================================

        GVL_Vision.xCollisionRod :=
            (GVL_Vision.rActualTCPX >= 607.5)
            AND
            (GVL_Vision.rActualTCPX <= 627.5)
            AND
            (GVL_Vision.rActualTCPY >= -293.0)
            AND
            (GVL_Vision.rActualTCPY <= -273.0)
            AND
            (GVL_Vision.rActualTCPZ >= 0.0)
            AND
            (GVL_Vision.rActualTCPZ <= 1450.0);


        // =================================================
        // MASTER LIVE COLLISION WARNING
        //
        // WARNING ONLY.
        // No robot stop or motion inhibition is generated.
        // =================================================

        GVL_Vision.xActualCollision :=
            GVL_Vision.xCollisionTable
            OR
            GVL_Vision.xCollisionConveyor
            OR
            GVL_Vision.xCollisionRod;


    ELSE

        GVL_Vision.xCollisionTable :=
            FALSE;

        GVL_Vision.xCollisionConveyor :=
            FALSE;

        GVL_Vision.xCollisionRod :=
            FALSE;

        GVL_Vision.xActualCollision :=
            FALSE;

    END_IF;


    // =====================================================
    // MLA
    //
    // Keep the movement parameters from the minimal
    // physically verified MLA program.
    // =====================================================

    mla(
        AxisGroup := AxisGroup,

        Execute :=
            xMLAExecute,

        Position :=
            activeTarget,

        CoordSystem :=
            SMC_COORD_SYSTEM.MCS,

        Velocity := 300,

        Acceleration := 800,

        Deceleration := 800,

        Jerk := 1500,

        BufferMode :=
            SM3_Common.MC_BUFFER_MODE.Buffered
    );


    // =====================================================
    // MLR
    // =====================================================

    mlr(
        AxisGroup := AxisGroup,

        Execute :=
            xMLRExecute,

        Distance :=
            activeDistance,

        CoordSystem :=
            SMC_COORD_SYSTEM.MCS,

        Velocity := 50,

        Acceleration := 300,

        Deceleration := 300,

        Jerk := 1000,

        BufferMode :=
            SM3_Common.MC_BUFFER_MODE.Buffered
    );


    // =====================================================
    // SOFTWARE-CONTROLLED GROUP STOP
    // =====================================================

    groupStop(
        AxisGroup := AxisGroup,

        Execute :=
            xGroupStopExecute,

        Deceleration := 800,

        Jerk := 1500,

        AccFactor := 1.0,

        JerkFactor := 1.0
    );


    // =====================================================
    // TIMERS
    // =====================================================

    tObjectSettle(
        IN :=
            xObjectSettleTimer,

        PT :=
            T#500MS
    );


    tMagnetGrip(
        IN :=
            xMagnetGripTimer,

        PT :=
            T#500MS
    );


    tBeforeReleaseDelay(
        IN :=
            xBeforeReleaseDelayTimer,

        PT :=
            T#1S
    );


    tMagnetRelease(
        IN :=
            xMagnetReleaseTimer,

        PT :=
            T#500MS
    );


    // =====================================================
    // DEFAULT CONVEYOR COMMAND
    // =====================================================

    xConveyorRunCmd := FALSE;


    // =====================================================
    // WATCH STOP
    // =====================================================

    IF xStopTask THEN

        xStopTask := FALSE;

        xStartTask := FALSE;


        xTaskRunning := FALSE;


        xFeedActive := FALSE;
        xConveyorRunCmd := FALSE;


        xMLAExecute := FALSE;
        xMLAActive := FALSE;


        xMLRExecute := FALSE;
        xMLRActive := FALSE;


        xObjectSettleTimer := FALSE;
        xMagnetGripTimer := FALSE;
        xBeforeReleaseDelayTimer := FALSE;
        xMagnetReleaseTimer := FALSE;


        // Cancel vision handshakes.
        GVL_Vision.xRequestPoseCapture :=
            FALSE;

        GVL_Vision.xRequestROICheck :=
            FALSE;

        GVL_Vision.xROIClear :=
            FALSE;


        // Do not automatically turn magnet OFF.
        // Robot may currently be carrying a part.


        xResetPending := FALSE;


        xGroupStopExecute := TRUE;


        taskState := 950;

    END_IF



    // =====================================================
    // WATCH RESET
    // =====================================================

    IF xResetTask THEN

        xResetTask := FALSE;

        xStartTask := FALSE;


        xTaskRunning := FALSE;


        xFeedActive := FALSE;
        xConveyorRunCmd := FALSE;


        xMLAExecute := FALSE;
        xMLAActive := FALSE;


        xMLRExecute := FALSE;
        xMLRActive := FALSE;


        xObjectSettleTimer := FALSE;
        xMagnetGripTimer := FALSE;
        xBeforeReleaseDelayTimer := FALSE;
        xMagnetReleaseTimer := FALSE;


        xResetPending := TRUE;


        xGroupStopExecute := TRUE;


        taskState := 950;

    END_IF



    // =====================================================
    // STATE MACHINE
    // =====================================================

    CASE taskState OF


        // =================================================
        // 0 - WAIT FOR START
        // =================================================

        0:

            xMLAExecute := FALSE;
            xMLAActive := FALSE;

            xMLRExecute := FALSE;
            xMLRActive := FALSE;


            IF xStartTask THEN

                xStartTask := FALSE;


                xTaskRunning := TRUE;
                xTaskFinished := FALSE;
                xTaskError := FALSE;


                IterationIndex := 0;

                CurrentPlaceY :=
                    BasePlaceY;


                xObjectDetected := FALSE;
                xObjectReady := FALSE;


                // Clean vision state.
                GVL_Vision.xObjectDetected :=
                    FALSE;

                GVL_Vision.xPoseValid :=
                    FALSE;

                GVL_Vision.xRequestPoseCapture :=
                    FALSE;

                GVL_Vision.xRequestROICheck :=
                    FALSE;

                GVL_Vision.xROIClear :=
                    FALSE;


                Magnet_DO6 := FALSE;


                // Start feeding immediately.
                xFeedActive := TRUE;


                // Robot goes to station simultaneously.
                taskState := 10;

            END_IF



        // =================================================
        // 10 - MLA TO STATION
        // =================================================

        10:

            activeTarget :=
                stationedPos;


            xMLAExecute := TRUE;
            xMLAActive := TRUE;


            taskState := 20;



        // =================================================
        // 20 - WAIT STATION COMMAND ACCEPTANCE
        // =================================================

        20:

            IF mla.CommandAccepted THEN

                xMLAExecute := FALSE;

                taskState := 30;


            ELSIF mla.Error THEN

                lastMLAErrorID :=
                    mla.ErrorID;

                xMLAExecute := FALSE;
                xMLAActive := FALSE;

                taskState := 900;

            END_IF



        // =================================================
        // 30 - WAIT UNTIL STATION REACHED
        // =================================================

        30:

            IF
                GVL.g_robotState.grs.GroupStandby
                AND
                NOT
                GVL.g_robotState.grs.GroupMoving
            THEN

                xMLAActive := FALSE;

                taskState := 40;

            END_IF



        // =================================================
        // 40 - WAIT FOR VALID STATIONARY OBJECT POSE
        // =================================================

        40:

            Magnet_DO6 := FALSE;


            IF
                xObjectReady
                AND
                GVL_Vision.xPoseValid
            THEN

                taskState := 50;

            END_IF



        // =================================================
        // 50 - COPY DYNAMIC PICK POSE
        //      AND START MLA TO PICK ABOVE
        // =================================================

        50:

            pickAbovePos.c.X :=
                GVL_Vision.rPickX;

            pickAbovePos.c.Y :=
                GVL_Vision.rPickY;

            pickAbovePos.c.Z :=
                GVL_Vision.rPickZ;


            pickAbovePos.c.A :=
                GVL_Vision.rPickA;

            pickAbovePos.c.B :=
                GVL_Vision.rPickB;

            pickAbovePos.c.C :=
                GVL_Vision.rPickC;


            // Local frozen pose now exists.
            GVL_Vision.xPoseValid :=
                FALSE;


            xObjectReady := FALSE;


            activeTarget :=
                pickAbovePos;


            xMLAExecute := TRUE;
            xMLAActive := TRUE;


            taskState := 60;



        // =================================================
        // 60 - WAIT PICK-ABOVE ACCEPTANCE
        // =================================================

        60:

            IF mla.CommandAccepted THEN

                xMLAExecute := FALSE;

                taskState := 70;


            ELSIF mla.Error THEN

                lastMLAErrorID :=
                    mla.ErrorID;

                xMLAExecute := FALSE;
                xMLAActive := FALSE;

                taskState := 900;

            END_IF



        // =================================================
        // 70 - PICK ABOVE REACHED
        // =================================================

        70:

            IF
                GVL.g_robotState.grs.GroupStandby
                AND
                NOT
                GVL.g_robotState.grs.GroupMoving
            THEN

                xMLAActive := FALSE;

                taskState := 80;

            END_IF



        // =================================================
        // 80 - MLR DOWN TO PICK
        // =================================================

        80:

            activeDistance.c.X := 0;
            activeDistance.c.Y := 0;
            activeDistance.c.Z :=
                -PickDownDistance;

            activeDistance.c.A := 0;
            activeDistance.c.B := 0;
            activeDistance.c.C := 0;


            xMLRExecute := TRUE;
            xMLRActive := TRUE;


            taskState := 90;



        // =================================================
        // 90 - WAIT PICK-DOWN ACCEPTANCE
        // =================================================

        90:

            IF mlr.CommandAccepted THEN

                xMLRExecute := FALSE;

                taskState := 100;


            ELSIF mlr.Error THEN

                lastMLRErrorID :=
                    mlr.ErrorID;

                xMLRExecute := FALSE;
                xMLRActive := FALSE;

                taskState := 900;

            END_IF



        // =================================================
        // 100 - PICK DOWN REACHED
        //       LOCK MAGNET
        // =================================================

        100:

            IF
                GVL.g_robotState.grs.GroupStandby
                AND
                NOT
                GVL.g_robotState.grs.GroupMoving
            THEN

                xMLRActive := FALSE;


                Magnet_DO6 := TRUE;


                xMagnetGripTimer := TRUE;


                taskState := 110;

            END_IF



        // =================================================
        // 110 - GRIP TIMER
        // =================================================

        110:

            Magnet_DO6 := TRUE;


            IF tMagnetGrip.Q THEN

                xMagnetGripTimer :=
                    FALSE;

                taskState := 120;

            END_IF



        // =================================================
        // 120 - MLR BACK UP TO PICK ABOVE
        // =================================================

        120:

            Magnet_DO6 := TRUE;


            activeDistance.c.X := 0;
            activeDistance.c.Y := 0;
            activeDistance.c.Z :=
                PickDownDistance;

            activeDistance.c.A := 0;
            activeDistance.c.B := 0;
            activeDistance.c.C := 0;


            xMLRExecute := TRUE;
            xMLRActive := TRUE;


            taskState := 130;



        // =================================================
        // 130 - WAIT PICK-UP ACCEPTANCE
        // =================================================

        130:

            Magnet_DO6 := TRUE;


            IF mlr.CommandAccepted THEN

                xMLRExecute := FALSE;

                taskState := 140;


            ELSIF mlr.Error THEN

                lastMLRErrorID :=
                    mlr.ErrorID;

                xMLRExecute := FALSE;
                xMLRActive := FALSE;

                taskState := 900;

            END_IF



        // =================================================
        // 140 - BACK AT PICK ABOVE WITH OBJECT
        // =================================================

        140:

            Magnet_DO6 := TRUE;


            IF
                GVL.g_robotState.grs.GroupStandby
                AND
                NOT
                GVL.g_robotState.grs.GroupMoving
            THEN

                xMLRActive := FALSE;

                taskState := 150;

            END_IF



        // =================================================
        // 150 - CALCULATE PLACE POSITION
        // =================================================

        150:

            CurrentPlaceY :=
                BasePlaceY
                +
                TO_LREAL(
                    IterationIndex
                )
                *
                PlacePitchY;


            placeAbovePos.c.X :=
                BasePlaceX;

            placeAbovePos.c.Y :=
                CurrentPlaceY;

            placeAbovePos.c.Z :=
                180.0;


            placeAbovePos.c.A :=
                148.0;

            placeAbovePos.c.B :=
                178.0;

            // Fixed molded-place orientation
            placeAbovePos.c.C :=
                -68.0;


            taskState := 160;



        // =================================================
        // 160 - MLA TO PLACE ABOVE
        // =================================================

        160:

            Magnet_DO6 := TRUE;


            activeTarget :=
                placeAbovePos;


            xMLAExecute := TRUE;
            xMLAActive := TRUE;


            taskState := 170;



        // =================================================
        // 170 - WAIT PLACE-ABOVE ACCEPTANCE
        // =================================================

        170:

            Magnet_DO6 := TRUE;


            IF mla.CommandAccepted THEN

                xMLAExecute := FALSE;

                taskState := 180;


            ELSIF mla.Error THEN

                lastMLAErrorID :=
                    mla.ErrorID;

                xMLAExecute := FALSE;
                xMLAActive := FALSE;

                taskState := 900;

            END_IF



        // =================================================
        // 180 - PLACE ABOVE REACHED
        //
        // Ask camera to verify ROI is clear.
        //
        // Robot does NOT wait.
        // =================================================

        180:

            Magnet_DO6 := TRUE;


            IF
                GVL.g_robotState.grs.GroupStandby
                AND
                NOT
                GVL.g_robotState.grs.GroupMoving
            THEN

                xMLAActive := FALSE;


                // Need more objects only after
                // iteration 0 and iteration 1.
                IF
                    IterationIndex
                    <
                    (TotalIterations - 1)
                THEN

                    GVL_Vision.xROIClear :=
                        FALSE;

                    GVL_Vision.xRequestROICheck :=
                        TRUE;

                END_IF


                taskState := 190;

            END_IF



        // =================================================
        // 190 - MLR DOWN TO PLACE
        // =================================================

        190:

            Magnet_DO6 := TRUE;


            activeDistance.c.X := 0;
            activeDistance.c.Y := 0;
            activeDistance.c.Z :=
                -PlaceDownDistance;

            activeDistance.c.A := 0;
            activeDistance.c.B := 0;
            activeDistance.c.C := 0;


            xMLRExecute := TRUE;
            xMLRActive := TRUE;


            taskState := 200;



        // =================================================
        // 200 - WAIT PLACE-DOWN ACCEPTANCE
        // =================================================

        200:

            Magnet_DO6 := TRUE;


            IF mlr.CommandAccepted THEN

                xMLRExecute := FALSE;

                taskState := 210;


            ELSIF mlr.Error THEN

                lastMLRErrorID :=
                    mlr.ErrorID;

                xMLRExecute := FALSE;
                xMLRActive := FALSE;

                taskState := 900;

            END_IF



        // =================================================
        // 210 - PLACE DOWN REACHED
        //       START 1 SECOND DELAY
        // =================================================

        210:

            Magnet_DO6 := TRUE;


            IF
                GVL.g_robotState.grs.GroupStandby
                AND
                NOT
                GVL.g_robotState.grs.GroupMoving
            THEN

                xMLRActive := FALSE;


                xBeforeReleaseDelayTimer :=
                    TRUE;


                taskState := 220;

            END_IF



        // =================================================
        // 220 - WAIT 1 SECOND
        // =================================================

        220:

            Magnet_DO6 := TRUE;


            IF tBeforeReleaseDelay.Q THEN

                xBeforeReleaseDelayTimer :=
                    FALSE;


                Magnet_DO6 := FALSE;


                xMagnetReleaseTimer :=
                    TRUE;


                taskState := 230;

            END_IF



        // =================================================
        // 230 - RELEASE SETTLING
        // =================================================

        230:

            Magnet_DO6 := FALSE;


            IF tMagnetRelease.Q THEN

                xMagnetReleaseTimer :=
                    FALSE;


                taskState := 240;

            END_IF



        // =================================================
        // 240 - MLR BACK TO PLACE ABOVE
        // =================================================

        240:

            Magnet_DO6 := FALSE;


            activeDistance.c.X := 0;
            activeDistance.c.Y := 0;
            activeDistance.c.Z :=
                PlaceDownDistance;

            activeDistance.c.A := 0;
            activeDistance.c.B := 0;
            activeDistance.c.C := 0;


            xMLRExecute := TRUE;
            xMLRActive := TRUE;


            taskState := 250;



        // =================================================
        // 250 - WAIT PLACE-UP ACCEPTANCE
        // =================================================

        250:

            Magnet_DO6 := FALSE;


            IF mlr.CommandAccepted THEN

                xMLRExecute := FALSE;

                taskState := 260;


            ELSIF mlr.Error THEN

                lastMLRErrorID :=
                    mlr.ErrorID;

                xMLRExecute := FALSE;
                xMLRActive := FALSE;

                taskState := 900;

            END_IF



        // =================================================
        // 260 - PLACE ABOVE AFTER RELEASE
        // =================================================

        260:

            Magnet_DO6 := FALSE;


            IF
                GVL.g_robotState.grs.GroupStandby
                AND
                NOT
                GVL.g_robotState.grs.GroupMoving
            THEN

                xMLRActive := FALSE;


                IterationIndex :=
                    IterationIndex + 1;


                // =========================================
                // ALL THREE OBJECTS DONE
                // =========================================

                IF
                    IterationIndex
                    >=
                    TotalIterations
                THEN

                    xFeedActive := FALSE;

                    taskState := 300;


                ELSE

                    // =====================================
                    // NEXT OBJECT ALREADY DETECTED,
                    // STOPPED, CAPTURED AND READY
                    // =====================================

                    IF
                        xObjectReady
                        AND
                        GVL_Vision.xPoseValid
                    THEN

                        taskState := 50;


                    ELSE

                        // No stationary pose available yet.
                        // Return to waiting station.
                        taskState := 270;

                    END_IF

                END_IF

            END_IF



        // =================================================
        // 270 - MLA TO STATION
        // =================================================

        270:

            Magnet_DO6 := FALSE;


            activeTarget :=
                stationedPos;


            xMLAExecute := TRUE;
            xMLAActive := TRUE;


            taskState := 280;



        // =================================================
        // 280 - WAIT STATION ACCEPTANCE
        // =================================================

        280:

            IF mla.CommandAccepted THEN

                xMLAExecute := FALSE;

                taskState := 290;


            ELSIF mla.Error THEN

                lastMLAErrorID :=
                    mla.ErrorID;

                xMLAExecute := FALSE;
                xMLAActive := FALSE;

                taskState := 900;

            END_IF



        // =================================================
        // 290 - STATION REACHED
        // =================================================

        290:

            IF
                GVL.g_robotState.grs.GroupStandby
                AND
                NOT
                GVL.g_robotState.grs.GroupMoving
            THEN

                xMLAActive := FALSE;


                taskState := 40;

            END_IF



        // =================================================
        // 300 - FINAL RETURN TO STATION
        // =================================================

        300:

            xFeedActive := FALSE;

            Magnet_DO6 := FALSE;


            activeTarget :=
                stationedPos;


            xMLAExecute := TRUE;
            xMLAActive := TRUE;


            taskState := 310;



        // =================================================
        // 310 - WAIT FINAL STATION ACCEPTANCE
        // =================================================

        310:

            IF mla.CommandAccepted THEN

                xMLAExecute := FALSE;

                taskState := 320;


            ELSIF mla.Error THEN

                lastMLAErrorID :=
                    mla.ErrorID;

                xMLAExecute := FALSE;
                xMLAActive := FALSE;

                taskState := 900;

            END_IF



        // =================================================
        // 320 - FINAL STATION REACHED
        // =================================================

        320:

            IF
                GVL.g_robotState.grs.GroupStandby
                AND
                NOT
                GVL.g_robotState.grs.GroupMoving
            THEN

                xMLAActive := FALSE;


                xTaskRunning := FALSE;

                xTaskFinished := TRUE;


                taskState := 330;

            END_IF



        // =================================================
        // 330 - FINISHED
        // =================================================

        330:

            xFeedActive := FALSE;

            xConveyorRunCmd := FALSE;

            Magnet_DO6 := FALSE;



        // =================================================
        // 900 - ERROR
        // =================================================

        900:

            xFeedActive := FALSE;

            xConveyorRunCmd := FALSE;


            xMLAExecute := FALSE;
            xMLAActive := FALSE;


            xMLRExecute := FALSE;
            xMLRActive := FALSE;


            xObjectSettleTimer := FALSE;
            xMagnetGripTimer := FALSE;
            xBeforeReleaseDelayTimer := FALSE;
            xMagnetReleaseTimer := FALSE;


            GVL_Vision.xRequestPoseCapture :=
                FALSE;


            xTaskRunning := FALSE;
            xTaskFinished := FALSE;
            xTaskError := TRUE;


            // Do not force magnet OFF.
            // Robot may be carrying a workpiece.



        // =================================================
        // 950 - CONTROLLED STOP
        // =================================================

        950:

            xFeedActive := FALSE;

            xConveyorRunCmd := FALSE;


            xMLAExecute := FALSE;

            xMLRExecute := FALSE;


            IF groupStop.Error THEN

                lastStopErrorID :=
                    groupStop.ErrorID;


                xGroupStopExecute := FALSE;


                xTaskError := TRUE;


                taskState := 900;


            ELSIF groupStop.Done THEN

                xGroupStopExecute :=
                    FALSE;


                // =========================================
                // RESET WAS REQUESTED
                // =========================================

                IF xResetPending THEN

                    xResetPending := FALSE;


                    Magnet_DO6 := FALSE;


                    IterationIndex := 0;


                    CurrentPlaceY :=
                        BasePlaceY;


                    xObjectDetected :=
                        FALSE;

                    xObjectReady :=
                        FALSE;


                    xTaskRunning :=
                        FALSE;

                    xTaskFinished :=
                        FALSE;

                    xTaskError :=
                        FALSE;


                    GVL_Vision.xObjectDetected :=
                        FALSE;

                    GVL_Vision.xPoseValid :=
                        FALSE;

                    GVL_Vision.xRequestPoseCapture :=
                        FALSE;

                    GVL_Vision.xRequestROICheck :=
                        FALSE;

                    GVL_Vision.xROIClear :=
                        FALSE;


                    taskState := 0;


                ELSE

                    // =====================================
                    // NORMAL STOP
                    // =====================================

                    taskState := 0;

                END_IF

            END_IF

    END_CASE



    // =====================================================
    // PARALLEL MOVING-OBJECT DETECTION
    // =====================================================
    //
    // IMPORTANT:
    //
    // OBJECT_DETECTED does NOT contain the pick pose.
    //
    // It only means:
    //
    // "the complete object entered the ROI."
    //
    // =====================================================

    IF xFeedActive THEN

        // Conveyor runs while searching.
        xConveyorRunCmd := TRUE;


        IF
            GVL_Vision.xObjectDetected
        THEN

            // =============================================
            // STOP CONVEYOR IMMEDIATELY
            // =============================================

            xConveyorRunCmd := FALSE;


            xFeedActive := FALSE;


            // Local process latch.
            xObjectDetected := TRUE;


            // Consume moving-camera event.
            GVL_Vision.xObjectDetected :=
                FALSE;


            // There must not be a stale pose.
            GVL_Vision.xPoseValid :=
                FALSE;


            // Ensure old request is gone.
            GVL_Vision.xRequestPoseCapture :=
                FALSE;


            // =============================================
            // START 500 MS SETTLING
            //
            // Conveyor is ALREADY OFF.
            // =============================================

            xObjectSettleTimer :=
                TRUE;

        END_IF

    END_IF



    // =====================================================
    // OBJECT SETTLING
    // =====================================================
    //
    // After 500 ms:
    //
    // ask Python to measure the final stationary pose.
    //
    // =====================================================

    IF xObjectDetected THEN

        xConveyorRunCmd :=
            FALSE;


        IF tObjectSettle.Q THEN

            xObjectSettleTimer :=
                FALSE;


            xObjectDetected :=
                FALSE;


            // =============================================
            // IMPORTANT:
            //
            // DO NOT SET xObjectReady here.
            //
            // Python has not sent the stationary pose yet.
            // =============================================

            GVL_Vision.xRequestPoseCapture :=
                TRUE;

        END_IF

    END_IF



    // =====================================================
    // STATIONARY POSE RECEIVED
    // =====================================================

    IF
        GVL_Vision.xRequestPoseCapture
        AND
        GVL_Vision.xPoseValid
    THEN

        // CAPTURE_POSE handshake complete.
        GVL_Vision.xRequestPoseCapture :=
            FALSE;


        // Robot may now use this frozen pose.
        xObjectReady :=
            TRUE;

    END_IF



    // =====================================================
    // PARALLEL ROI-CLEAR / CONVEYOR RESTART
    // =====================================================

    IF
        xTaskRunning
        AND
        GVL_Vision.xRequestROICheck
        AND
        GVL_Vision.xROIClear
    THEN

        // Previous workpiece/robot has cleared ROI.
        // Feed next workpiece.
        xFeedActive := TRUE;


        GVL_Vision.xROIClear :=
            FALSE;


        GVL_Vision.xRequestROICheck :=
            FALSE;

    END_IF



    // =====================================================
    // PHYSICAL CONVEYOR OUTPUT
    // =====================================================

    Conveyor_DO4 :=
        xConveyorRunCmd;

END_IF
