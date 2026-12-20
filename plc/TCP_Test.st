PROGRAM TCP_Test

VAR
    // =====================================================
    // SOCKET HANDLES
    // =====================================================

    hServerSocket : POINTER TO BYTE;
    hClientSocket : POINTER TO BYTE;


    // =====================================================
    // ADDRESSES
    // =====================================================

    serverAddr : SOCKADDRESS;
    clientAddr : SOCKADDRESS;

    clientAddrSize : DINT;


    // =====================================================
    // NETWORK
    // =====================================================

    sServerIP : STRING := '192.168.0.11';

    serverPort : UINT := 5001;


    // =====================================================
    // SO_REUSEADDR
    // =====================================================

    reuseAddrValue : DINT := 1;

    resultReuseAddr : UDINT := 0;


    // =====================================================
    // SELECT
    // =====================================================

    readSet : SOCKET_FD_SET;

    selectTimeout : SOCKET_TIMEVAL;

    readySockets : DINT := 0;

    xServerSocketReady : BOOL := FALSE;
    xClientDataReady : BOOL := FALSE;


    // =====================================================
    // RECEIVE
    // =====================================================

    sRxChunk : STRING(255) := '';
    sRxAccum : STRING(255) := '';
    sRxMessage : STRING(255) := '';

    receivedBytes : __XINT := 0;

    resultRecv : UDINT := 0;

    iTerm : INT := 0;


    // =====================================================
    // POSE PARSER
    // =====================================================

    sParse : STRING(255) := '';
    sToken : STRING(80) := '';

    iSep : INT := 0;

    xPoseParseOK : BOOL := FALSE;

    // Watch/debug
    xPoseReceived : BOOL := FALSE;


    // =====================================================
    // SEND
    // =====================================================

    sSendMessage : STRING(80) := '';

    sentBytes : __XINT := 0;

    resultSend : UDINT := 0;


    // =====================================================
    // ONE-SHOT SEND LATCHES
    // =====================================================

    // CAPTURE_POSE=1 has been sent for current request
    xCapturePoseSent : BOOL := FALSE;

    // CHECK_ROI=1 has been sent for current request
    xROICheckSent : BOOL := FALSE;


    // =====================================================
    // RECEIVE STATUS FOR WATCH
    // =====================================================

    xObjectDetectedReceived : BOOL := FALSE;

    xROIClearReceived : BOOL := FALSE;


    // =====================================================
    // SOCKET RESULTS
    // =====================================================

    resultIP : UDINT := 0;
    resultCreate : UDINT := 0;
    resultBind : UDINT := 0;
    resultListen : UDINT := 0;

    resultFdZero : UDINT := 0;
    resultFdInit : UDINT := 0;
    resultSelect : UDINT := 0;

    resultAccept : UDINT := 0;

    resultCloseClient : UDINT := 0;
    resultCloseServer : UDINT := 0;


    // =====================================================
    // SERVER STATUS
    // =====================================================

    xInit : BOOL := FALSE;

    xServerReady : BOOL := FALSE;
    xClientConnected : BOOL := FALSE;

    xServerError : BOOL := FALSE;


    // =====================================================
    // CLEAN SHUTDOWN
    // =====================================================

    xShutdownTCP : BOOL := FALSE;

    xTCPStopped : BOOL := FALSE;

END_VAR

// =========================================================
// CLEAN TCP SHUTDOWN
// =========================================================

IF xShutdownTCP THEN

    // -----------------------------------------------------
    // CLOSE CLIENT
    // -----------------------------------------------------

    IF xClientConnected THEN

        resultCloseClient := SysSockClose(
            hSocket := hClientSocket
        );

        hClientSocket := 0;

        xClientConnected := FALSE;
        xClientDataReady := FALSE;

    END_IF


    // -----------------------------------------------------
    // CLOSE SERVER
    // -----------------------------------------------------

    IF xServerReady THEN

        resultCloseServer := SysSockClose(
            hSocket := hServerSocket
        );

        hServerSocket := 0;

    END_IF


    xServerReady := FALSE;
    xServerSocketReady := FALSE;

    xCapturePoseSent := FALSE;
    xROICheckSent := FALSE;

    xObjectDetectedReceived := FALSE;
    xROIClearReceived := FALSE;
    xPoseReceived := FALSE;

    sRxChunk := '';
    sRxAccum := '';
    sRxMessage := '';

    GVL_Vision.xObjectDetected := FALSE;
    GVL_Vision.xPoseValid := FALSE;

    GVL_Vision.xRequestPoseCapture := FALSE;

    GVL_Vision.xRequestROICheck := FALSE;
    GVL_Vision.xROIClear := FALSE;


    // =====================================================
    // COLLISION WARNING RESET
    // =====================================================

    GVL_Vision.xTargetCollision := FALSE;


    xInit := FALSE;

    xServerError := FALSE;

    xTCPStopped := TRUE;

END_IF



// =========================================================
// NORMAL TCP OPERATION
// =========================================================

IF NOT xShutdownTCP THEN

    xTCPStopped := FALSE;


    // =====================================================
    // SERVER INITIALIZATION
    // =====================================================

    IF NOT xInit THEN

        serverAddr.sin_family :=
            SysSocket.SOCKET_AF_INET;


        serverAddr.sin_port :=
            SysSockHtons(
                serverPort
            );


        resultIP := SysSockInetAddr(
            szIPAddress := sServerIP,
            pInAddr :=
                ADR(
                    serverAddr.sin_addr.ulAddr
                )
        );


        hServerSocket := SysSockCreate(
            iAddressFamily :=
                SysSocket.SOCKET_AF_INET,

            diType :=
                SysSocket.SOCKET_STREAM,

            diProtocol :=
                SysSocket.SOCKET_IPPROTO_TCP,

            pResult :=
                ADR(resultCreate)
        );


        reuseAddrValue := 1;


        resultReuseAddr := SysSockSetOption(
            hSocket := hServerSocket,

            diLevel :=
                SysSocket.SOCKET_SOL,

            diOption :=
                SysSocket.SOCKET_SO_REUSEADDR,

            pdiOptionValue :=
                ADR(reuseAddrValue),

            diOptionLen :=
                SIZEOF(reuseAddrValue)
        );


        resultBind := SysSockBind(
            hSocket := hServerSocket,

            pSockAddr :=
                ADR(serverAddr),

            diSockAddrSize :=
                SIZEOF(serverAddr)
        );


        resultListen := SysSockListen(
            hSocket := hServerSocket,
            diMaxConnections := 1
        );


        selectTimeout.tv_sec := 0;
        selectTimeout.tv_usec := 0;


        IF
            (resultIP = 0)
            AND
            (resultCreate = 0)
            AND
            (resultReuseAddr = 0)
            AND
            (resultBind = 0)
            AND
            (resultListen = 0)
        THEN

            xServerReady := TRUE;
            xServerError := FALSE;

        ELSE

            xServerReady := FALSE;
            xServerError := TRUE;

        END_IF


        xInit := TRUE;

    END_IF



    // =====================================================
    // ACCEPT PYTHON CLIENT
    // =====================================================

    IF
        xServerReady
        AND
        NOT xClientConnected
    THEN

        resultFdZero :=
            SysSockFdZero(
                pfs := readSet
            );


        resultFdInit :=
            SysSockFdInit(
                hSocket := hServerSocket,
                pfs := readSet
            );


        readySockets := 0;


        resultSelect :=
            SysSockSelect(
                diWidth :=
                    SysSocket.SOCKET_FD_SETSIZE,

                pfdRead :=
                    ADR(readSet),

                pfdWrite := 0,

                pfdExcept := 0,

                ptvTimeout :=
                    ADR(selectTimeout),

                pdiReady :=
                    ADR(readySockets)
            );


        xServerSocketReady :=
            SysSockFdIsset(
                hSocket := hServerSocket,
                pfs := readSet
            );


        IF
            (readySockets > 0)
            AND
            xServerSocketReady
        THEN

            clientAddrSize :=
                SIZEOF(clientAddr);


            hClientSocket :=
                SysSockAccept(
                    hSocket :=
                        hServerSocket,

                    pSockAddr :=
                        ADR(clientAddr),

                    pdiSockAddrSize :=
                        ADR(clientAddrSize),

                    pResult :=
                        ADR(resultAccept)
                );


            IF resultAccept = 0 THEN

                xClientConnected := TRUE;

                sRxChunk := '';
                sRxAccum := '';
                sRxMessage := '';

                receivedBytes := 0;

                xCapturePoseSent := FALSE;
                xROICheckSent := FALSE;

                xObjectDetectedReceived := FALSE;
                xROIClearReceived := FALSE;
                xPoseReceived := FALSE;

            END_IF

        END_IF

    END_IF



    // =====================================================
    // RECEIVE FROM PYTHON
    // =====================================================

    IF xClientConnected THEN

        resultFdZero :=
            SysSockFdZero(
                pfs := readSet
            );


        resultFdInit :=
            SysSockFdInit(
                hSocket :=
                    hClientSocket,

                pfs :=
                    readSet
            );


        readySockets := 0;


        resultSelect :=
            SysSockSelect(
                diWidth :=
                    SysSocket.SOCKET_FD_SETSIZE,

                pfdRead :=
                    ADR(readSet),

                pfdWrite := 0,

                pfdExcept := 0,

                ptvTimeout :=
                    ADR(selectTimeout),

                pdiReady :=
                    ADR(readySockets)
            );


        xClientDataReady :=
            SysSockFdIsset(
                hSocket :=
                    hClientSocket,

                pfs :=
                    readSet
            );


        IF
            (readySockets > 0)
            AND
            xClientDataReady
        THEN

            // Clear first so received bytes are followed
            // by STRING zero termination.
            sRxChunk := '';


            receivedBytes :=
                SysSockRecv(
                    hSocket :=
                        hClientSocket,

                    pbyBuffer :=
                        ADR(sRxChunk),

                    diBufferSize := 254,

                    diFlags := 0,

                    pResult :=
                        ADR(resultRecv)
                );


            IF receivedBytes > 0 THEN

                sRxAccum :=
                    CONCAT(
                        sRxAccum,
                        sRxChunk
                    );


            ELSE

                // -----------------------------------------
                // CLIENT DISCONNECTED
                // -----------------------------------------

                resultCloseClient :=
                    SysSockClose(
                        hSocket :=
                            hClientSocket
                    );


                hClientSocket := 0;

                xClientConnected := FALSE;
                xClientDataReady := FALSE;

                xCapturePoseSent := FALSE;
                xROICheckSent := FALSE;

                sRxChunk := '';
                sRxAccum := '';
                sRxMessage := '';

            END_IF

        END_IF

    END_IF



    // =====================================================
    // PROCESS ONE COMPLETE '#' MESSAGE PER PLC SCAN
    // =====================================================

    iTerm :=
        FIND(
            sRxAccum,
            '#'
        );


    IF iTerm > 0 THEN

        sRxMessage :=
            LEFT(
                sRxAccum,
                iTerm - 1
            );


        // Remove processed message including '#'
        sRxAccum :=
            DELETE(
                sRxAccum,
                iTerm,
                1
            );


        // =================================================
        // OBJECT_DETECTED=1
        //
        // This means:
        // complete workpiece has entered ROI.
        //
        // NO POSE is available yet.
        // =================================================

        IF
            sRxMessage
            =
            'OBJECT_DETECTED=1'
        THEN

            GVL_Vision.xObjectDetected :=
                TRUE;

            xObjectDetectedReceived :=
                TRUE;


        // =================================================
        // POSE,X,Y,Z,A,B,C
        //
        // This pose was measured AFTER:
        //
        // conveyor stop
        // 500 ms settle
        // CAPTURE_POSE
        // 30 stationary frames
        // =================================================

        ELSIF
            LEFT(
                sRxMessage,
                5
            )
            =
            'POSE,'
        THEN

            xPoseParseOK := TRUE;


            // Remove "POSE,"
            sParse :=
                DELETE(
                    sRxMessage,
                    5,
                    1
                );


            // =============================================
            // X
            // =============================================

            iSep :=
                FIND(
                    sParse,
                    ','
                );


            IF iSep > 1 THEN

                sToken :=
                    LEFT(
                        sParse,
                        iSep - 1
                    );

                GVL_Vision.rPickX :=
                    STRING_TO_LREAL(
                        sToken
                    );

                sParse :=
                    DELETE(
                        sParse,
                        iSep,
                        1
                    );

            ELSE

                xPoseParseOK := FALSE;

            END_IF


            // =============================================
            // Y
            // =============================================

            iSep :=
                FIND(
                    sParse,
                    ','
                );


            IF
                xPoseParseOK
                AND
                (iSep > 1)
            THEN

                sToken :=
                    LEFT(
                        sParse,
                        iSep - 1
                    );

                GVL_Vision.rPickY :=
                    STRING_TO_LREAL(
                        sToken
                    );

                sParse :=
                    DELETE(
                        sParse,
                        iSep,
                        1
                    );

            ELSE

                xPoseParseOK := FALSE;

            END_IF


            // =============================================
            // Z
            // =============================================

            iSep :=
                FIND(
                    sParse,
                    ','
                );


            IF
                xPoseParseOK
                AND
                (iSep > 1)
            THEN

                sToken :=
                    LEFT(
                        sParse,
                        iSep - 1
                    );

                GVL_Vision.rPickZ :=
                    STRING_TO_LREAL(
                        sToken
                    );

                sParse :=
                    DELETE(
                        sParse,
                        iSep,
                        1
                    );

            ELSE

                xPoseParseOK := FALSE;

            END_IF


            // =============================================
            // A
            // =============================================

            iSep :=
                FIND(
                    sParse,
                    ','
                );


            IF
                xPoseParseOK
                AND
                (iSep > 1)
            THEN

                sToken :=
                    LEFT(
                        sParse,
                        iSep - 1
                    );

                GVL_Vision.rPickA :=
                    STRING_TO_LREAL(
                        sToken
                    );

                sParse :=
                    DELETE(
                        sParse,
                        iSep,
                        1
                    );

            ELSE

                xPoseParseOK := FALSE;

            END_IF


            // =============================================
            // B
            // =============================================

            iSep :=
                FIND(
                    sParse,
                    ','
                );


            IF
                xPoseParseOK
                AND
                (iSep > 1)
            THEN

                sToken :=
                    LEFT(
                        sParse,
                        iSep - 1
                    );

                GVL_Vision.rPickB :=
                    STRING_TO_LREAL(
                        sToken
                    );

                sParse :=
                    DELETE(
                        sParse,
                        iSep,
                        1
                    );

            ELSE

                xPoseParseOK := FALSE;

            END_IF


            // =============================================
            // C
            // Remaining text
            // =============================================

            IF xPoseParseOK THEN

                GVL_Vision.rPickC :=
                    STRING_TO_LREAL(
                        sParse
                    );


                // -----------------------------------------
                // Stationary pose is now complete.
                // -----------------------------------------

                GVL_Vision.xPoseValid :=
                    TRUE;

                xPoseReceived :=
                    TRUE;

            END_IF


        // =================================================
        // ROI_CLEAR=1
        // =================================================

        ELSIF
            sRxMessage
            =
            'ROI_CLEAR=1'
        THEN

            xROIClearReceived :=
                TRUE;

            GVL_Vision.xROIClear :=
                TRUE;

        END_IF

    END_IF



    // =====================================================
    // PLC -> PYTHON
    // CAPTURE_POSE=1
    // =====================================================

    IF
        xClientConnected
        AND
        GVL_Vision.xRequestPoseCapture
        AND
        NOT xCapturePoseSent
    THEN

        sSendMessage :=
            'CAPTURE_POSE=1#';


        sentBytes :=
            SysSockSend(
                hSocket :=
                    hClientSocket,

                pbyBuffer :=
                    ADR(sSendMessage),

                diBufferSize :=
                    LEN(sSendMessage),

                diFlags := 0,

                pResult :=
                    ADR(resultSend)
            );


        IF
            (resultSend = 0)
            AND
            (sentBytes > 0)
        THEN

            xCapturePoseSent :=
                TRUE;

        END_IF

    END_IF



    // =====================================================
    // CAPTURE REQUEST COMPLETE
    //
    // Reset one-shot latch only when PLC lowers request.
    // =====================================================

    IF
        NOT
        GVL_Vision.xRequestPoseCapture
    THEN

        xCapturePoseSent :=
            FALSE;

    END_IF



    // =====================================================
    // PLC -> PYTHON
    // CHECK_ROI=1
    // =====================================================

    IF
        xClientConnected
        AND
        GVL_Vision.xRequestROICheck
        AND
        NOT xROICheckSent
    THEN

        sSendMessage :=
            'CHECK_ROI=1#';


        sentBytes :=
            SysSockSend(
                hSocket :=
                    hClientSocket,

                pbyBuffer :=
                    ADR(sSendMessage),

                diBufferSize :=
                    LEN(sSendMessage),

                diFlags := 0,

                pResult :=
                    ADR(resultSend)
            );


        IF
            (resultSend = 0)
            AND
            (sentBytes > 0)
        THEN

            xROICheckSent :=
                TRUE;

            xROIClearReceived :=
                FALSE;

        END_IF

    END_IF



    // =====================================================
    // ROI REQUEST COMPLETE
    // =====================================================

    IF
        NOT
        GVL_Vision.xRequestROICheck
    THEN

        xROICheckSent :=
            FALSE;

    END_IF



    // =====================================================
    // COLLISION WARNING CALCULATION
    //
    // Conveyor approximation:
    //
    // X = -725 ... +725 mm
    // Y = -518 ... -263 mm
    // Z =    0 ...   80 mm
    //
    // TEST MODE:
    // Uses rCollisionTestX/Y/Z.
    //
    // NORMAL MODE:
    // Uses the actual target X/Y/Z received from Python.
    //
    // WARNING ONLY.
    // Does NOT stop or inhibit robot motion.
    // =====================================================

    IF GVL_Vision.xCollisionTestEnable THEN

        // -------------------------------------------------
        // ARTIFICIAL TEST COORDINATES
        // -------------------------------------------------

        GVL_Vision.xTargetCollision :=
            (GVL_Vision.rCollisionTestX >= -725.0)
            AND
            (GVL_Vision.rCollisionTestX <= 725.0)
            AND
            (GVL_Vision.rCollisionTestY >= -518.0)
            AND
            (GVL_Vision.rCollisionTestY <= -263.0)
            AND
            (GVL_Vision.rCollisionTestZ >= 0.0)
            AND
            (GVL_Vision.rCollisionTestZ <= 80.0);

    ELSE

        // -------------------------------------------------
        // REAL TARGET RECEIVED FROM PYTHON
        // -------------------------------------------------

        GVL_Vision.xTargetCollision :=
            (GVL_Vision.rPickX >= -725.0)
            AND
            (GVL_Vision.rPickX <= 725.0)
            AND
            (GVL_Vision.rPickY >= -518.0)
            AND
            (GVL_Vision.rPickY <= -263.0)
            AND
            (GVL_Vision.rPickZ >= 0.0)
            AND
            (GVL_Vision.rPickZ <= 80.0);

    END_IF;

END_IF
