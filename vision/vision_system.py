# ============================================================
# FINAL 10-POINT RED-TCP -> ROBOT XY CALIBRATION
# ============================================================




# ============================================================
# ROI CLEAR / REARM
# ============================================================

CLEAR_MIN_AREA = 300

CLEAR_FRAMES_REQUIRED = 5


# ============================================================
# DISPLAY
# ============================================================

DISPLAY_SCALE = 6


RED = (0, 0, 255)

GREEN = (0, 255, 0)

YELLOW = (0, 255, 255)

CYAN = (255, 255, 0)

WHITE = (255, 255, 255)


# ============================================================
# ANGLE HELPERS
# ============================================================

def angle_difference(a, b):

    return abs(
        wrap180(
            a - b
        )
    )


def circular_mean_deg(angles):

    if len(angles) == 0:

        return None


    radians = np.deg2rad(
        np.asarray(
            angles,
            dtype=np.float64
        )
    )


    mean_sin = np.mean(
        np.sin(radians)
    )

    mean_cos = np.mean(
        np.cos(radians)
    )


    angle = math.degrees(
        math.atan2(
            mean_sin,
            mean_cos
        )
    )


    if angle < 0:

        angle += 360.0


    return float(angle)


# ============================================================
# MULTI-FRAME HEAD VOTING
# ============================================================

def calculate_final_head_angle(
    frame_angles
):

    if len(frame_angles) == 0:

        return None, 0.0


    # --------------------------------------------------------
    # First determine the common AXIS ignoring 180 ambiguity.
    # --------------------------------------------------------

    doubled_angles = [

        (
            2.0 * angle
        )
        %
        360.0

        for angle
        in frame_angles
    ]


    doubled_mean = circular_mean_deg(
        doubled_angles
    )


    if doubled_mean is None:

        return None, 0.0


    candidate_1 = (
        doubled_mean
        /
        2.0
    ) % 360.0


    candidate_2 = (
        candidate_1
        +
        180.0
    ) % 360.0


    votes_1 = []

    votes_2 = []


    for angle in frame_angles:

        d1 = angle_difference(
            angle,
            candidate_1
        )

        d2 = angle_difference(
            angle,
            candidate_2
        )


        if d1 <= d2:

            votes_1.append(
                angle
            )

        else:

            votes_2.append(
                angle
            )


    total = (
        len(votes_1)
        +
        len(votes_2)
    )


    if total == 0:

        return None, 0.0


    winning_count = max(
        len(votes_1),
        len(votes_2)
    )


    confidence = (
        winning_count
        /
        total
    )


    if len(votes_1) >= len(votes_2):

        final_angle = circular_mean_deg(
            votes_1
        )

    else:

        final_angle = circular_mean_deg(
            votes_2
        )


    return (
        final_angle,
        confidence
    )


# ============================================================
# MIN AREA RECT LONG AXIS
# ============================================================

def calculate_rect_axis(contour):

    rect = cv2.minAreaRect(
        contour
    )


    box = cv2.boxPoints(
        rect
    )


    box = np.asarray(
        box,
        dtype=np.float32
    )


    best_dx = 1.0

    best_dy = 0.0

    best_length = -1.0


    for i in range(4):

        p1 = box[i]

        p2 = box[
            (i + 1) % 4
        ]


        dx = float(
            p2[0] - p1[0]
        )


        dy = float(
            p2[1] - p1[1]
        )


        length = math.hypot(
            dx,
            dy
        )


        if length > best_length:

            best_length = length

            best_dx = dx

            best_dy = dy


    vector_length = math.hypot(
        best_dx,
        best_dy
    )


    if vector_length <= 0.000001:

        axis_x = 1.0

        axis_y = 0.0


    else:

        axis_x = (
            best_dx
            /
            vector_length
        )


        axis_y = (
            best_dy
            /
            vector_length
        )


    axis_angle = math.degrees(
        math.atan2(
            -axis_y,
            axis_x
        )
    )


    if axis_angle < 0:

        axis_angle += 360.0


    return (
        axis_angle,
        axis_x,
        axis_y,
        box
    )


# ============================================================
# ROBUST END WIDTH
# ============================================================

def robust_end_width(values):

    if len(values) < MIN_END_POINTS:

        return None


    values = np.asarray(
        values,
        dtype=np.float64
    )


    low = np.percentile(
        values,
        10
    )


    high = np.percentile(
        values,
        90
    )


    return float(
        high - low
    )


# ============================================================
# DETERMINE HEAD FROM OUTER ENDS
# ============================================================

def determine_head_from_ends(
    contour,
    center_x,
    center_y,
    axis_x,
    axis_y
):

    points = contour.reshape(
        -1,
        2
    ).astype(
        np.float64
    )


    center = np.array(
        [
            center_x,
            center_y
        ],
        dtype=np.float64
    )


    relative = (
        points
        -
        center
    )


    longitudinal = (
        relative[:, 0] * axis_x
        +
        relative[:, 1] * axis_y
    )


    perp_x = -axis_y

    perp_y = axis_x


    transverse = (
        relative[:, 0] * perp_x
        +
        relative[:, 1] * perp_y
    )


    minimum = float(
        np.min(
            longitudinal
        )
    )


    maximum = float(
        np.max(
            longitudinal
        )
    )


    object_length = (
        maximum
        -
        minimum
    )


    if object_length <= 0.000001:

        return (
            None,
            0.0,
            0.0,
            axis_x,
            axis_y
        )


    end_length = (
        object_length
        *
        HEAD_END_FRACTION
    )


    negative_limit = (
        minimum
        +
        end_length
    )


    positive_limit = (
        maximum
        -
        end_length
    )


    negative_values = (
        transverse[
            longitudinal
            <=
            negative_limit
        ]
    )


    positive_values = (
        transverse[
            longitudinal
            >=
            positive_limit
        ]
    )


    negative_width = robust_end_width(
        negative_values
    )


    positive_width = robust_end_width(
        positive_values
    )


    if (
        negative_width is None
        or
        positive_width is None
    ):

        return (
            None,
            0.0,
            0.0,
            axis_x,
            axis_y
        )


    # --------------------------------------------------------
    # Wider end = workpiece head.
    # --------------------------------------------------------

    if positive_width >= negative_width:

        head_x = axis_x

        head_y = axis_y


    else:

        head_x = -axis_x

        head_y = -axis_y


    head_angle = math.degrees(
        math.atan2(
            -head_y,
            head_x
        )
    )


    if head_angle < 0:

        head_angle += 360.0


    return (
        head_angle,
        positive_width,
        negative_width,
        head_x,
        head_y
    )


# ============================================================
# INITIAL REFERENCE TCP
# ============================================================
#
# Used ONLY when R is pressed.
#
# ============================================================

def calculate_initial_tcp(
    center_u,
    center_v,
    head_x,
    head_y
):

    forward_x = head_x

    forward_y = head_y


    side_x = -head_y

    side_y = head_x


    tcp_u = int(
        round(

            center_u

            +

            FORWARD_OFFSET_PX
            *
            forward_x

            +

            SIDE_OFFSET_PX
            *
            side_x
        )
    )


    tcp_v = int(
        round(

            center_v

            +

            FORWARD_OFFSET_PX
            *
            forward_y

            +

            SIDE_OFFSET_PX
            *
            side_y
        )
    )


    return (
        tcp_u,
        tcp_v
    )


# ============================================================
# BUILD FILLED OBJECT MASK
# ============================================================

def build_object_mask(
    shape,
    contour
):

    object_mask = np.zeros(
        shape,
        dtype=np.uint8
    )


    cv2.drawContours(
        object_mask,
        [
            contour
        ],
        -1,
        255,
        thickness=-1
    )


    return object_mask


# ============================================================
# LARGE REGISTRATION CANVAS
# ============================================================

def put_on_canvas(mask):

    height, width = (
        mask.shape
    )


    canvas_height = (
        height * 3
    )


    canvas_width = (
        width * 3
    )


    canvas = np.zeros(
        (
            canvas_height,
            canvas_width
        ),
        dtype=np.uint8
    )


    offset_x = width

    offset_y = height


    canvas[
        offset_y:
        offset_y + height,

        offset_x:
        offset_x + width
    ] = mask


    return (
        canvas,
        offset_x,
        offset_y
    )


# ============================================================
# REFERENCE REGISTRATION
# ============================================================

def register_reference_to_current(
    reference_mask,
    current_mask,
    reference_tcp,
    reference_angle,
    current_angle
):

    (
        reference_canvas,
        offset_x,
        offset_y
    ) = put_on_canvas(
        reference_mask
    )


    (
        current_canvas,
        _,
        _
    ) = put_on_canvas(
        current_mask
    )


    canvas_height, canvas_width = (
        reference_canvas.shape
    )


    canvas_center = (
        canvas_width / 2.0,
        canvas_height / 2.0
    )


    # --------------------------------------------------------
    # Current directional head angle relative to reference.
    # --------------------------------------------------------

    delta_angle = wrap180(
        current_angle
        -
        reference_angle
    )


    rotation_matrix = (
        cv2.getRotationMatrix2D(
            canvas_center,
            delta_angle,
            1.0
        )
    )


    # --------------------------------------------------------
    # Rotate reference shape.
    # --------------------------------------------------------

    rotated_reference = (
        cv2.warpAffine(
            reference_canvas,
            rotation_matrix,
            (
                canvas_width,
                canvas_height
            ),
            flags=cv2.INTER_NEAREST,
            borderValue=0
        )
    )


    # --------------------------------------------------------
    # Reference TCP -> canvas.
    # --------------------------------------------------------

    tcp_canvas = np.array(
        [
            reference_tcp[0]
            +
            offset_x,

            reference_tcp[1]
            +
            offset_y,

            1.0
        ],
        dtype=np.float64
    )


    # --------------------------------------------------------
    # Rotate TCP with exact same rotation.
    # --------------------------------------------------------

    rotated_tcp = (
        rotation_matrix
        @
        tcp_canvas
    )


    reference_float = (
        rotated_reference.astype(
            np.float32
        )
        /
        255.0
    )


    current_float = (
        current_canvas.astype(
            np.float32
        )
        /
        255.0
    )


    hanning = (
        cv2.createHanningWindow(
            (
                canvas_width,
                canvas_height
            ),
            cv2.CV_32F
        )
    )


    (
        shift,
        response
    ) = cv2.phaseCorrelate(
        reference_float,
        current_float,
        hanning
    )


    shift_x = float(
        shift[0]
    )


    shift_y = float(
        shift[1]
    )


    registered_canvas_u = (
        rotated_tcp[0]
        +
        shift_x
    )


    registered_canvas_v = (
        rotated_tcp[1]
        +
        shift_y
    )


    registered_local_u = (
        registered_canvas_u
        -
        offset_x
    )


    registered_local_v = (
        registered_canvas_v
        -
        offset_y
    )


    return (
        registered_local_u,
        registered_local_v,
        float(response)
    )


# ============================================================
# TCP SEND
# ============================================================

def send_message(message):

    packet = (
        message
        +
        "#"
    )


    client.sendall(
        packet.encode(
            "ascii"
        )
    )


    print()
    print(
        f"TX -> CODESYS: {message}"
    )


# ============================================================
# TCP CONNECTION
# ============================================================

print()
print(
    f"Connecting to PLC "
    f"{PLC_IP}:{PLC_PORT}..."
)


client = socket.socket(
    socket.AF_INET,
    socket.SOCK_STREAM
)


client.connect(
    (
        PLC_IP,
        PLC_PORT
    )
)


client.setblocking(
    False
)


print(
    "TCP connected successfully."
)


# ============================================================
# REALSENSE
# ============================================================

pipeline = rs.pipeline()

config = rs.config()


config.enable_stream(
    rs.stream.color,
    640,
    480,
    rs.format.bgr8,
    30
)


print(
    "Starting RealSense..."
)


pipeline.start(
    config
)


print(
    "RealSense started."
)


# ============================================================
# PROGRAM STATE
# ============================================================

background = None


# ------------------------------------------------------------
# Stored reference
# ------------------------------------------------------------

reference_saved = False

reference_mask = None

reference_tcp = None

reference_angle = None


# ------------------------------------------------------------
# Reference-removal state
#
# After pressing R, the reference object must leave the ROI
# before production detection is armed.
# ------------------------------------------------------------

waiting_for_reference_removal = False

reference_clear_counter = 0


# ------------------------------------------------------------
# Production detection state
# ------------------------------------------------------------

vision_armed = False


# ------------------------------------------------------------
# We sent OBJECT_DETECTED and are waiting for PLC to stop
# conveyor + wait 500ms + send CAPTURE_POSE.
# ------------------------------------------------------------

waiting_for_pose_request = False


# ------------------------------------------------------------
# PLC has requested stationary pose measurement.
# ------------------------------------------------------------

capturing_pose = False


# ------------------------------------------------------------
# ROI-clear handshake after robot removes production object.
# ------------------------------------------------------------

roi_check_requested = False

clear_frame_counter = 0


# ------------------------------------------------------------
# Stationary samples
# ------------------------------------------------------------

pose_u_samples = []

pose_v_samples = []

pose_angle_samples = []

pose_match_samples = []


# ------------------------------------------------------------
# TCP receive buffer
# ------------------------------------------------------------

tcp_receive_text = ""


# ============================================================
# STARTUP INFORMATION
# ============================================================

print()
print(
    "================================================"
)

print(
    "REGISTERED STATIONARY TCP VISION"
)

print(
    "================================================"
)

print(
    f"ROI = {ROI}"
)

print(
    f"FORWARD_OFFSET_PX = "
    f"{FORWARD_OFFSET_PX}"
)

print(
    f"SIDE_OFFSET_PX = "
    f"{SIDE_OFFSET_PX}"
)

print()

print(
    "B = capture EMPTY ROI background"
)

print(
    "R = save reference workpiece"
)

print(
    "C = clear reference"
)

print(
    "Q = quit"
)

print()

print(
    "Startup procedure:"
)

print(
    "1. ROI empty -> B"
)

print(
    "2. Put reference workpiece -> R"
)

print(
    "3. Remove reference workpiece"
)

print(
    "4. Wait for VISION ARMED"
)

print(
    "5. Set xStartTask = TRUE"
)

print()

print(
    "Production:"
)

print(
    "FULL OBJECT"
)

print(
    "-> OBJECT_DETECTED"
)

print(
    "-> conveyor STOP"
)

print(
    "-> 500ms"
)

print(
    "-> CAPTURE_POSE"
)

print(
    "-> red TCP registration"
)

print(
    "-> 30 stationary frames"
)

print(
    "-> POSE to PLC"
)

print(
    "================================================"
)


# ============================================================
# MAIN LOOP
# ============================================================

try:

    while True:

        # ====================================================
        # RECEIVE PLC COMMANDS
        # ====================================================

        try:

            data = client.recv(
                1024
            )


            if data:

                tcp_receive_text += (
                    data.decode(
                        "ascii",
                        errors="ignore"
                    )
                )


                while "#" in tcp_receive_text:

                    (
                        message,
                        tcp_receive_text
                    ) = tcp_receive_text.split(
                        "#",
                        1
                    )


                    # ========================================
                    # CAPTURE POSE
                    # ========================================

                    if (
                        message
                        ==
                        "CAPTURE_POSE=1"
                    ):

                        print()

                        print(
                            "RX <- CODESYS: "
                            "CAPTURE_POSE=1"
                        )


                        pose_u_samples.clear()

                        pose_v_samples.clear()

                        pose_angle_samples.clear()

                        pose_match_samples.clear()


                        capturing_pose = True

                        waiting_for_pose_request = False


                        print(
                            "Conveyor stopped and settled."
                        )

                        print(
                            "Starting stationary "
                            "registered TCP capture..."
                        )


                    # ========================================
                    # CHECK ROI
                    # ========================================

                    elif (
                        message
                        ==
                        "CHECK_ROI=1"
                    ):

                        print()

                        print(
                            "RX <- CODESYS: "
                            "CHECK_ROI=1"
                        )


                        roi_check_requested = True

                        clear_frame_counter = 0


            elif data == b"":

                print()

                print(
                    "PLC closed TCP connection."
                )

                break


        except BlockingIOError:

            pass


        # ====================================================
        # REALSENSE FRAME
        # ====================================================

        try:

            frames = (
                pipeline.wait_for_frames(
                    timeout_ms=5000
                )
            )


        except RuntimeError as error:

            print()

            print(
                f"RealSense timeout: {error}"
            )

            print(
                "Waiting for camera recovery..."
            )

            continue


        color_frame = (
            frames.get_color_frame()
        )


        if not color_frame:

            continue


        frame = np.asanyarray(
            color_frame.get_data()
        )


        full_display = (
            frame.copy()
        )


        # ====================================================
        # ROI
        # ====================================================

        (
            roi_x,
            roi_y,
            roi_w,
            roi_h
        ) = ROI


        roi_frame = frame[
            roi_y:
            roi_y + roi_h,

            roi_x:
            roi_x + roi_w
        ]


        roi_display = (
            roi_frame.copy()
        )


        cv2.rectangle(
            full_display,
            (
                roi_x,
                roi_y
            ),
            (
                roi_x + roi_w,
                roi_y + roi_h
            ),
            CYAN,
            2
        )


        # ====================================================
        # CURRENT FRAME DEFAULTS
        # ====================================================

        current_contour = None

        current_object_mask = None


        current_center_u = None

        current_center_v = None


        current_head_angle = None

        current_head_x = None

        current_head_y = None


        current_tcp_local_u = None

        current_tcp_local_v = None


        current_tcp_global_u = None

        current_tcp_global_v = None


        current_match = None


        full_object = False

        roi_is_clear = True


        # ====================================================
        # VISION PROCESSING
        # ====================================================

        if background is not None:

            # ------------------------------------------------
            # Gray
            # ------------------------------------------------

            gray = cv2.cvtColor(
                roi_frame,
                cv2.COLOR_BGR2GRAY
            )


            # ------------------------------------------------
            # Blur
            # ------------------------------------------------

            gray = cv2.GaussianBlur(
                gray,
                (
                    5,
                    5
                ),
                0
            )


            # ------------------------------------------------
            # Background difference
            # ------------------------------------------------

            difference = cv2.absdiff(
                background,
                gray
            )


            # ------------------------------------------------
            # Threshold
            # ------------------------------------------------

            _, mask = cv2.threshold(
                difference,
                DIFFERENCE_THRESHOLD,
                255,
                cv2.THRESH_BINARY
            )


            # ------------------------------------------------
            # Morphology
            # ------------------------------------------------

            kernel = np.ones(
                (
                    5,
                    5
                ),
                np.uint8
            )


            mask = cv2.morphologyEx(
                mask,
                cv2.MORPH_OPEN,
                kernel
            )


            mask = cv2.morphologyEx(
                mask,
                cv2.MORPH_CLOSE,
                kernel
            )


            mask = cv2.dilate(
                mask,
                kernel,
                iterations=1
            )


            # =================================================
            # CONTOURS
            # =================================================

            contours, _ = cv2.findContours(
                mask,
                cv2.RETR_EXTERNAL,
                cv2.CHAIN_APPROX_SIMPLE
            )


            # =================================================
            # ROI CLEAR CHECK
            # =================================================

            roi_is_clear = True


            for contour in contours:

                if (
                    cv2.contourArea(
                        contour
                    )
                    >
                    CLEAR_MIN_AREA
                ):

                    roi_is_clear = False

                    break


            # =================================================
            # VALID WORKPIECE CONTOURS
            # =================================================

            valid_objects = []


            for contour in contours:

                area = cv2.contourArea(
                    contour
                )


                if (
                    MIN_OBJECT_AREA
                    <
                    area
                    <
                    MAX_OBJECT_AREA
                ):

                    valid_objects.append(
                        contour
                    )


            # =================================================
            # PROCESS LARGEST OBJECT
            # =================================================

            if valid_objects:

                current_contour = max(
                    valid_objects,
                    key=cv2.contourArea
                )


                moments = cv2.moments(
                    current_contour
                )


                if moments["m00"] != 0:

                    # =========================================
                    # CENTROID
                    #
                    # Diagnostic/head calculation only.
                    #
                    # Production TCP does NOT use this directly.
                    # =========================================

                    current_center_u = int(
                        round(
                            moments["m10"]
                            /
                            moments["m00"]
                        )
                    )


                    current_center_v = int(
                        round(
                            moments["m01"]
                            /
                            moments["m00"]
                        )
                    )


                    # =========================================
                    # FULL OBJECT CHECK
                    #
                    # No SAFE_MARGIN.
                    #
                    # Object only needs to be completely
                    # inside actual ROI boundaries.
                    # =========================================

                    (
                        bx,
                        by,
                        bw,
                        bh
                    ) = cv2.boundingRect(
                        current_contour
                    )


                    full_object = (

                        bx > 0

                        and

                        by > 0

                        and

                        (
                            bx + bw
                        )
                        <
                        roi_w

                        and

                        (
                            by + bh
                        )
                        <
                        roi_h
                    )


                    # =========================================
                    # LONG AXIS
                    # =========================================

                    (
                        axis_angle,
                        axis_x,
                        axis_y,
                        rect_box
                    ) = calculate_rect_axis(
                        current_contour
                    )


                    # =========================================
                    # HEAD DIRECTION
                    # =========================================

                    (
                        current_head_angle,
                        positive_width,
                        negative_width,
                        current_head_x,
                        current_head_y
                    ) = determine_head_from_ends(

                        current_contour,

                        current_center_u,
                        current_center_v,

                        axis_x,
                        axis_y
                    )


                    # =========================================
                    # FILLED OBJECT MASK
                    # =========================================

                    current_object_mask = (
                        build_object_mask(
                            (
                                roi_h,
                                roi_w
                            ),
                            current_contour
                        )
                    )


                    # =========================================
                    # REFERENCE SETUP:
                    #
                    # Before R, show temporary red point so
                    # reference TCP can be visually confirmed.
                    # =========================================

                    if (
                        not reference_saved

                        and

                        current_head_angle
                        is not None
                    ):

                        (
                            temp_tcp_u,
                            temp_tcp_v
                        ) = calculate_initial_tcp(

                            current_center_u,
                            current_center_v,

                            current_head_x,
                            current_head_y
                        )


                        current_tcp_local_u = float(
                            temp_tcp_u
                        )


                        current_tcp_local_v = float(
                            temp_tcp_v
                        )


                    # =========================================
                    # PRODUCTION RED TCP:
                    #
                    # IMPORTANT:
                    #
                    # Registration/red dot is calculated ONLY
                    # after PLC requests CAPTURE_POSE.
                    #
                    # Therefore:
                    #
                    # moving object -> NO registered TCP used
                    # stopped object -> registered TCP
                    # =========================================

                    elif (
                        reference_saved

                        and

                        capturing_pose

                        and

                        current_head_angle
                        is not None

                        and

                        current_object_mask
                        is not None
                    ):

                        (
                            registered_u,
                            registered_v,
                            registration_response
                        ) = register_reference_to_current(

                            reference_mask,
                            current_object_mask,

                            reference_tcp,

                            reference_angle,
                            current_head_angle
                        )


                        current_tcp_local_u = float(
                            registered_u
                        )


                        current_tcp_local_v = float(
                            registered_v
                        )


                        current_match = float(
                            registration_response
                        )


                        current_tcp_global_u = (
                            roi_x
                            +
                            current_tcp_local_u
                        )


                        current_tcp_global_v = (
                            roi_y
                            +
                            current_tcp_local_v
                        )


                    # =========================================
                    # DRAW CONTOUR
                    # =========================================

                    cv2.drawContours(
                        roi_display,
                        [
                            current_contour
                        ],
                        -1,
                        GREEN,
                        1
                    )


                    # =========================================
                    # DRAW ROTATED RECTANGLE
                    # =========================================

                    cv2.drawContours(
                        roi_display,
                        [
                            np.int32(
                                rect_box
                            )
                        ],
                        0,
                        CYAN,
                        1
                    )


                    # =========================================
                    # GREEN CENTROID
                    #
                    # Diagnostic only.
                    # =========================================

                    cv2.circle(
                        roi_display,
                        (
                            current_center_u,
                            current_center_v
                        ),
                        2,
                        GREEN,
                        -1
                    )


                    # =========================================
                    # YELLOW HEAD ARROW
                    # =========================================

                    if (
                        current_head_angle
                        is not None
                    ):

                        arrow_length = 30


                        arrow_u = int(
                            current_center_u
                            +
                            current_head_x
                            *
                            arrow_length
                        )


                        arrow_v = int(
                            current_center_v
                            +
                            current_head_y
                            *
                            arrow_length
                        )


                        cv2.arrowedLine(
                            roi_display,
                            (
                                current_center_u,
                                current_center_v
                            ),
                            (
                                arrow_u,
                                arrow_v
                            ),
                            YELLOW,
                            2,
                            tipLength=0.30
                        )


                    # =========================================
                    # RED TCP
                    #
                    # During reference setup:
                    # temporary red point shown.
                    #
                    # During production:
                    # red point shown ONLY during stationary
                    # CAPTURE_POSE measurement.
                    # =========================================

                    if (
                        current_tcp_local_u
                        is not None

                        and

                        current_tcp_local_v
                        is not None
                    ):

                        red_u = int(
                            round(
                                current_tcp_local_u
                            )
                        )


                        red_v = int(
                            round(
                                current_tcp_local_v
                            )
                        )


                        cv2.circle(
                            roi_display,
                            (
                                red_u,
                                red_v
                            ),
                            RED_DOT_SIZE,
                            RED,
                            -1
                        )


                    # =========================================
                    # MOVING OBJECT DETECTION
                    #
                    # CRITICAL:
                    #
                    # NO registration condition here.
                    #
                    # Complete object inside ROI is enough to
                    # stop conveyor.
                    # =========================================

                    if (
                        vision_armed

                        and

                        reference_saved

                        and

                        full_object

                        and

                        not capturing_pose

                        and

                        not waiting_for_pose_request
                    ):

                        send_message(
                            "OBJECT_DETECTED=1"
                        )


                        vision_armed = False

                        waiting_for_pose_request = True


                        print()

                        print(
                            "======================================"
                        )

                        print(
                            "FULL WORKPIECE INSIDE ROI"
                        )

                        print(
                            "======================================"
                        )

                        print(
                            "OBJECT_DETECTED sent to PLC."
                        )

                        print(
                            "Conveyor should STOP now."
                        )

                        print(
                            "Waiting for PLC 500 ms settle..."
                        )

                        print(
                            "Waiting for CAPTURE_POSE..."
                        )


                    # =========================================
                    # STATIONARY REGISTERED TCP COLLECTION
                    # =========================================

                    registration_ok = (

                        current_match
                        is not None

                        and

                        current_match
                        >=
                        MIN_REGISTRATION_RESPONSE
                    )


                    if (
                        capturing_pose

                        and

                        full_object

                        and

                        reference_saved

                        and

                        registration_ok

                        and

                        current_head_angle
                        is not None

                        and

                        current_tcp_global_u
                        is not None

                        and

                        current_tcp_global_v
                        is not None
                    ):

                        pose_u_samples.append(
                            current_tcp_global_u
                        )


                        pose_v_samples.append(
                            current_tcp_global_v
                        )


                        pose_angle_samples.append(
                            current_head_angle
                        )


                        pose_match_samples.append(
                            current_match
                        )


                        print(
                            f"\r"
                            f"Stationary red-TCP capture: "
                            f"{len(pose_u_samples)}"
                            f"/{POSE_SAMPLE_COUNT}",
                            end="",
                            flush=True
                        )


                        # =====================================
                        # 30 GOOD STATIONARY FRAMES
                        # =====================================

                        if (
                            len(pose_u_samples)
                            >=
                            POSE_SAMPLE_COUNT
                        ):

                            # ---------------------------------
                            # Median registered red TCP point
                            # ---------------------------------

                            final_u = float(
                                np.median(
                                    pose_u_samples
                                )
                            )


                            final_v = float(
                                np.median(
                                    pose_v_samples
                                )
                            )


                            # ---------------------------------
                            # Stability range
                            # ---------------------------------

                            u_range = float(
                                max(
                                    pose_u_samples
                                )
                                -
                                min(
                                    pose_u_samples
                                )
                            )


                            v_range = float(
                                max(
                                    pose_v_samples
                                )
                                -
                                min(
                                    pose_v_samples
                                )
                            )


                            # ---------------------------------
                            # Stable directional angle
                            # ---------------------------------

                            (
                                final_angle,
                                head_confidence
                            ) = calculate_final_head_angle(
                                pose_angle_samples
                            )


                            # ---------------------------------
                            # Registration quality
                            # ---------------------------------

                            median_match = float(
                                np.median(
                                    pose_match_samples
                                )
                            )


                            # =================================
                            # RESULTS
                            # =================================

                            print()

                            print(
                                "======================================"
                            )

                            print(
                                "FINAL STATIONARY REGISTERED TCP"
                            )

                            print(
                                "======================================"
                            )


                            print(
                                f"TCP U median = "
                                f"{final_u:.2f}"
                            )


                            print(
                                f"TCP V median = "
                                f"{final_v:.2f}"
                            )


                            print(
                                f"U range = "
                                f"{u_range:.2f} px"
                            )


                            print(
                                f"V range = "
                                f"{v_range:.2f} px"
                            )


                            if (
                                final_angle
                                is not None
                            ):

                                print(
                                    f"Head angle = "
                                    f"{final_angle:.2f} deg"
                                )


                            print(
                                f"Head confidence = "
                                f"{head_confidence * 100:.1f}%"
                            )


                            print(
                                f"Median MATCH = "
                                f"{median_match:.3f}"
                            )


                            # =================================
                            # VALIDATE STATIONARY MEASUREMENT
                            # =================================

                            pose_is_valid = (

                                final_angle
                                is not None

                                and

                                u_range
                                <=
                                MAX_U_RANGE

                                and

                                v_range
                                <=
                                MAX_V_RANGE

                                and

                                head_confidence
                                >=
                                MIN_HEAD_CONFIDENCE

                                and

                                median_match
                                >=
                                MIN_REGISTRATION_RESPONSE
                            )


                            # =================================
                            # A6 REFERENCE / SAFETY
                            # =================================

                            predicted_a6 = None


                            if (
                                final_angle
                                is not None
                            ):

                                predicted_a6 = (
                                    camera_angle_to_a6(
                                        final_angle
                                    )
                                )


                                print(
                                    f"Predicted A6 = "
                                    f"{predicted_a6:.2f} deg"
                                )


                                if (
                                    abs(
                                        predicted_a6
                                    )
                                    >
                                    A6_LIMIT
                                ):

                                    pose_is_valid = False


                                    print(
                                        "POSE REJECTED:"
                                    )

                                    print(
                                        "Predicted A6 exceeds "
                                        "+/-177 degree limit."
                                    )


                            # =================================
                            # VALID -> ROBOT POSE
                            # =================================

                            if pose_is_valid:

                                (
                                    robot_x,
                                    robot_y
                                ) = camera_to_robot_xy(
                                    final_u,
                                    final_v
                                )


                                robot_z = (
                                    PICK_ABOVE_Z
                                )


                                robot_a = (
                                    ROBOT_A
                                )


                                robot_b = (
                                    ROBOT_B
                                )


                                robot_c = (
                                    camera_angle_to_robot_c(
                                        final_angle
                                    )
                                )


                                print()

                                print(
                                    "======================================"
                                )

                                print(
                                    "FINAL ROBOT PICK POSE"
                                )

                                print(
                                    "======================================"
                                )


                                print(
                                    f"X = {robot_x:.3f}"
                                )


                                print(
                                    f"Y = {robot_y:.3f}"
                                )


                                print(
                                    f"Z = {robot_z:.3f}"
                                )


                                print(
                                    f"A = {robot_a:.3f}"
                                )


                                print(
                                    f"B = {robot_b:.3f}"
                                )


                                print(
                                    f"C = {robot_c:.3f}"
                                )


                                print(
                                    f"A6 reference = "
                                    f"{predicted_a6:.3f}"
                                )


                                pose_message = (

                                    "POSE,"
                                    f"{robot_x:.3f},"
                                    f"{robot_y:.3f},"
                                    f"{robot_z:.3f},"
                                    f"{robot_a:.3f},"
                                    f"{robot_b:.3f},"
                                    f"{robot_c:.3f}"
                                )


                                send_message(
                                    pose_message
                                )


                                print(
                                    "POSE VALID AND SENT."
                                )


                                capturing_pose = False


                            # =================================
                            # INVALID -> TRY FRESH 30 FRAMES
                            # =================================

                            else:

                                print()

                                print(
                                    "POSE NOT ACCEPTED."
                                )


                                print(
                                    "Taking another fresh "
                                    "30 stationary frames..."
                                )


                            # =================================
                            # RESET SAMPLE BATCH
                            # =================================

                            pose_u_samples.clear()

                            pose_v_samples.clear()

                            pose_angle_samples.clear()

                            pose_match_samples.clear()


                    # =========================================
                    # DISPLAY INFORMATION
                    # =========================================

                    cv2.putText(
                        roi_display,
                        (
                            f"FULL="
                            f"{full_object}"
                        ),
                        (
                            2,
                            14
                        ),
                        cv2.FONT_HERSHEY_SIMPLEX,
                        0.25,
                        RED,
                        1
                    )


                    if (
                        current_head_angle
                        is not None
                    ):

                        cv2.putText(
                            roi_display,
                            (
                                f"ANG="
                                f"{current_head_angle:.1f}"
                            ),
                            (
                                2,
                                28
                            ),
                            cv2.FONT_HERSHEY_SIMPLEX,
                            0.25,
                            RED,
                            1
                        )


                    if (
                        capturing_pose

                        and

                        current_tcp_global_u
                        is not None
                    ):

                        cv2.putText(
                            roi_display,
                            (
                                f"TCP="
                                f"{current_tcp_global_u:.1f},"
                                f"{current_tcp_global_v:.1f}"
                            ),
                            (
                                2,
                                42
                            ),
                            cv2.FONT_HERSHEY_SIMPLEX,
                            0.22,
                            RED,
                            1
                        )


                    if (
                        current_match
                        is not None
                    ):

                        cv2.putText(
                            roi_display,
                            (
                                f"MATCH="
                                f"{current_match:.2f}"
                            ),
                            (
                                2,
                                56
                            ),
                            cv2.FONT_HERSHEY_SIMPLEX,
                            0.22,
                            RED,
                            1
                        )


                    # =========================================
                    # STATUS
                    # =========================================

                    if capturing_pose:

                        status_text = (
                            f"CAPTURE "
                            f"{len(pose_u_samples)}"
                            f"/{POSE_SAMPLE_COUNT}"
                        )


                    elif waiting_for_pose_request:

                        status_text = (
                            "WAIT PLC"
                        )


                    elif vision_armed:

                        status_text = (
                            "ARMED"
                        )


                    elif waiting_for_reference_removal:

                        status_text = (
                            "REMOVE REF"
                        )


                    elif not reference_saved:

                        status_text = (
                            "NEED REF"
                        )


                    else:

                        status_text = (
                            "DISARMED"
                        )


                    cv2.putText(
                        roi_display,
                        status_text,
                        (
                            2,
                            70
                        ),
                        cv2.FONT_HERSHEY_SIMPLEX,
                        0.23,
                        RED,
                        1
                    )


            # =================================================
            # REFERENCE REMOVAL
            # =================================================
            #
            # Pressing R must NOT make the reference object
            # become production Object 1.
            #
            # Production vision is armed only after the
            # reference is removed and ROI is clear.
            #
            # =================================================

            if (
                waiting_for_reference_removal
            ):

                if roi_is_clear:

                    reference_clear_counter += 1

                else:

                    reference_clear_counter = 0


                if (
                    reference_clear_counter
                    >=
                    CLEAR_FRAMES_REQUIRED
                ):

                    waiting_for_reference_removal = False

                    reference_clear_counter = 0


                    vision_armed = True


                    print()

                    print(
                        "Reference workpiece removed."
                    )

                    print(
                        "ROI CLEAR."
                    )

                    print(
                        "VISION ARMED."
                    )

                    print(
                        "You may now set "
                        "xStartTask = TRUE."
                    )


            # =================================================
            # ROI CLEAR AFTER ROBOT PICK
            # =================================================

            if roi_check_requested:

                if roi_is_clear:

                    clear_frame_counter += 1

                else:

                    clear_frame_counter = 0


                if (
                    clear_frame_counter
                    >=
                    CLEAR_FRAMES_REQUIRED
                ):

                    send_message(
                        "ROI_CLEAR=1"
                    )


                    vision_armed = True

                    waiting_for_pose_request = False

                    capturing_pose = False


                    roi_check_requested = False

                    clear_frame_counter = 0


                    pose_u_samples.clear()

                    pose_v_samples.clear()

                    pose_angle_samples.clear()

                    pose_match_samples.clear()


                    print()

                    print(
                        "ROI confirmed CLEAR."
                    )

                    print(
                        "Vision RE-ARMED "
                        "for next object."
                    )


            cv2.imshow(
                "Foreground Mask",
                mask
            )


        # ====================================================
        # BACKGROUND NOT CAPTURED
        # ====================================================

        else:

            cv2.putText(
                roi_display,
                "EMPTY ROI -> PRESS B",
                (
                    3,
                    25
                ),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.35,
                RED,
                1
            )


        # ====================================================
        # DISPLAY
        # ====================================================

        roi_large = cv2.resize(
            roi_display,
            None,
            fx=DISPLAY_SCALE,
            fy=DISPLAY_SCALE,
            interpolation=cv2.INTER_NEAREST
        )


        cv2.imshow(
            "Registered Robot Vision",
            roi_large
        )


        cv2.imshow(
            "Full Camera",
            full_display
        )


        # ====================================================
        # KEYBOARD
        # ====================================================

        key = (
            cv2.waitKey(
                10
            )
            &
            0xFF
        )


        # ====================================================
        # B = EMPTY BACKGROUND
        # ====================================================

        if key in (
            ord("b"),
            ord("B")
        ):

            empty_roi = frame[
                roi_y:
                roi_y + roi_h,

                roi_x:
                roi_x + roi_w
            ]


            gray_background = cv2.cvtColor(
                empty_roi,
                cv2.COLOR_BGR2GRAY
            )


            background = cv2.GaussianBlur(
                gray_background,
                (
                    5,
                    5
                ),
                0
            )


            # ------------------------------------------------
            # Reset everything related to reference/production.
            # ------------------------------------------------

            reference_saved = False

            reference_mask = None

            reference_tcp = None

            reference_angle = None


            waiting_for_reference_removal = False

            reference_clear_counter = 0


            vision_armed = False

            waiting_for_pose_request = False

            capturing_pose = False


            roi_check_requested = False

            clear_frame_counter = 0


            pose_u_samples.clear()

            pose_v_samples.clear()

            pose_angle_samples.clear()

            pose_match_samples.clear()


            print()

            print(
                "Empty background captured."
            )

            print(
                "Reference cleared."
            )

            print(
                "Place the reference workpiece "
                "and press R."
            )


        # ====================================================
        # R = SAVE REFERENCE
        # ====================================================

        elif key in (
            ord("r"),
            ord("R")
        ):

            if (
                current_object_mask
                is not None

                and

                current_head_angle
                is not None

                and

                current_center_u
                is not None

                and

                current_center_v
                is not None
            ):

                # ---------------------------------------------
                # Define reference TCP from the physical
                # workpiece frame.
                # ---------------------------------------------

                (
                    ref_tcp_u,
                    ref_tcp_v
                ) = calculate_initial_tcp(

                    current_center_u,
                    current_center_v,

                    current_head_x,
                    current_head_y
                )


                reference_mask = (
                    current_object_mask.copy()
                )


                reference_tcp = (
                    float(
                        ref_tcp_u
                    ),
                    float(
                        ref_tcp_v
                    )
                )


                reference_angle = float(
                    current_head_angle
                )


                reference_saved = True


                # ---------------------------------------------
                # Do NOT arm production yet.
                #
                # User must physically remove reference.
                # ---------------------------------------------

                vision_armed = False


                waiting_for_reference_removal = True

                reference_clear_counter = 0


                print()

                print(
                    "======================================"
                )

                print(
                    "REFERENCE SAVED"
                )

                print(
                    "======================================"
                )


                print(
                    f"Reference angle = "
                    f"{reference_angle:.2f} deg"
                )


                print(
                    f"Reference TCP local = "
                    f"("
                    f"{reference_tcp[0]:.1f}, "
                    f"{reference_tcp[1]:.1f}"
                    f")"
                )


                print(
                    f"Reference TCP global = "
                    f"("
                    f"{roi_x + reference_tcp[0]:.1f}, "
                    f"{roi_y + reference_tcp[1]:.1f}"
                    f")"
                )


                print()

                print(
                    "REMOVE THE REFERENCE WORKPIECE."
                )

                print(
                    "Python will automatically arm "
                    "after ROI becomes empty."
                )


                print(
                    "======================================"
                )


            else:

                print()

                print(
                    "No valid reference workpiece "
                    "detected."
                )


        # ====================================================
        # C = CLEAR REFERENCE
        # ====================================================

        elif key in (
            ord("c"),
            ord("C")
        ):

            reference_saved = False

            reference_mask = None

            reference_tcp = None

            reference_angle = None


            waiting_for_reference_removal = False

            reference_clear_counter = 0


            vision_armed = False


            print()

            print(
                "Reference cleared."
            )


        # ====================================================
        # Q = QUIT
        # ====================================================

        elif key in (
            ord("q"),
            ord("Q")
        ):

            break


# ============================================================
# CLEANUP
# ============================================================

finally:

    print()

    print(
        "Stopping RealSense..."
    )


    try:

        pipeline.stop()

    except Exception:

        pass


    cv2.destroyAllWindows()


    print(
        "Closing TCP..."
    )


    try:

        client.close()

    except Exception:

        pass


    print(
        "Program stopped."
    )