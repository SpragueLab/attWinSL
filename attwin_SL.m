%% attwin_SL.m
% AttWindow - Statistical Learning (Wright, J. Honors Thesis)
%
% Additional singleton task with central cues indicating attentional window
% p.conditions will be n_trials x # cols
% - col 1: attn cond (1 = valid cue; 2 = neutral cue)
% - col 2: dist cond (0 = absent; 1 = in window; 2 = out window [for valid trials only])


clear; clc
dbstop if error
try

    %% subj info, filenames, etc

    p.root = pwd; % assign the current working directory

    % get subject info
    prompt =      {'SubjID', 'Practice (1 = yes, 2 = no)','Session number', 'Run Number','Random seed', 'display (1 = fMRI, 2 = behavioral room)', 'Eye tracking (0 = no, 1 = yes)', 'Target type (1 = shape, 2 = color)'};
    % creates a cell array of strings (to be used as a label for each input field)

    s = round(sum(120*clock)); % create a vector using the current date and time

    % put in some default answers
    default_ans = {'999', '2', 'SL', '1', num2str(s), '2', '0', '1'};

    box = inputdlg(prompt, 'Enter Subject Information...', 1, default_ans); % creates a dialogue box

    if length(box) == length(default_ans)

        p.subjID = char(box{1});
        p.practice = str2double(box{2});
        p.session = strtrim(char(box{3}));
        p.run_num = str2double(box{4});
        p.rnd_seed = str2double(box{5});
        p.display = str2double(box{6});
        p.eye_tracking = str2double(box{7});
        p.targetType = str2double(box{8});

        rng('default');
        rng(p.rnd_seed);

    else
        return
    end

    % ---------- NEW: choose save folder by target type (1 -> attdataSL, 2 -> attdataSL2) ----------
    dirName = 'attdataSL';
    winTag = 'attWindowSL';
    if p.targetType == 2
        dirName = 'attdataSL2';
        winTag = 'attWindowSL2';
    end

    % Top-level data dir: shape/attdataSL (or attdataSL2)
    p.dataRoot = fullfile(p.root, dirName);
    if ~isfolder(p.dataRoot), mkdir(p.dataRoot); end

    % Subject dir: shape/attdataSL/sub999
    p.subFolder = ['sub' p.subjID];
    p.subDir    = fullfile(p.dataRoot, p.subFolder);
    if ~isfolder(p.subDir), mkdir(p.subDir); end

    % saving file
    p.date = datestr(now,30);

    if p.practice == 1
        p.fn = fullfile(p.subDir, sprintf( ...
            'practice_s%s_sess%s_r%02d_tt%d_%s_%s.mat', ...
            p.subjID, p.session, p.run_num, p.targetType, winTag, p.date));
    else
        p.fn = fullfile(p.subDir, sprintf( ...
            's%s_sess%s_r%02d_tt%d_%s_%s.mat', ...
            p.subjID, p.session, p.run_num, p.targetType, winTag, p.date));
    end

    % loading correct trial matrix
    test_blocks = [1 2 9 10 11 12];
    if ismember(p.run_num, test_blocks)
        prefix = 'TestTrialMatrix';
    else
        prefix = 'LearningTrialMatrix';
    end

    % matrices are stored in p.subDir (NOT p.root/sub999)
    files = dir(fullfile(p.subDir, sprintf('%s_s%s_t%d_*.mat', ...
        prefix, p.subjID, p.targetType)));

    assert(~isempty(files), 'No %s matrix found for subj %s session %s in: %s', ...
        prefix, p.subjID, p.session, p.subDir);


    % Pick most recent by timestamp
    [~, idx] = max([files.datenum]);
    matPath = fullfile(p.subDir, files(idx).name);


    tmp = load(matPath);

    % Depending how you saved it, p.conditions may be at tmp.p.conditions or tmp.conditions
    if isfield(tmp, 'p') && isfield(tmp.p, 'conditions')
        allConds = tmp.p.conditions;
    elseif isfield(tmp, 'conditions')
        allConds = tmp.conditions;
    else
        error('Matrix file does not contain conditions (expected tmp.p.conditions or tmp.conditions).');
    end
    clear tmp

    % If your matrix includes run number as last column:
    runMask = (allConds(:, end) == p.run_num);
    assert(any(runMask), 'No trials found for run %d in %s', p.run_num, matPath);

    p.conditions = allConds(runMask, :);
    p.n_trials   = size(p.conditions, 1);


    if p.eye_tracking == 1 % if there is eyetracking, then save the file name as something different
        p.et_fn = sprintf('s%s_r%02.f', p.subjID((end-2):end), p.run_num);

    end

    if p.display == 1     % fMRI BOLD
        p.scr_height = 39; % cm 35.5?
        p.viewing_distance = 110; % cm
    elseif p.display == 2 % behavior
        p.scr_height = 30;
        p.viewing_distance = 52; % cm
    end

    %% General Preferences

    %----Screen stuff----------------------------------------------------------
    AssertOpenGL; % bail if current version of PTB does not use
    s = max(Screen('Screens')); % selecting the highest screen #, usually an external monitor to display stimuli

    HideCursor;
    Screen('Preferences', 'SkipSyncTests', 1); % REMOVE THIS LATER
    Screen('Preference', 'SyncTestSettings', .01, 50, .1, 5); % use this to avoid sync test annoyances


    [w, p.s_rect] = Screen('OpenWindow', s, [0 0 0]); % opens a full screen window assigning the handle w to that window

    % load gamma table
    % if display == 1        % fMRI BOLD
    %     which_gt = ;
    %     new_gt  = which_gt.gammaTable1;
    % elseif p.display == 2 % behavior
    which_gt = load('gammatable_SU_2025-12-11.mat');
    new_gt  = which_gt.gammaTable1;
    % end

    orig_gt = Screen('ReadNormalizedGammaTable', w);
    orig_gt = Screen('LoadNormalizedGammaTable', w, new_gt * [1 1 1]);


    Screen('BlendFunction', w, GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

    % and the screen rectangle p.s_rect (for coordinates)
    center = [(p.s_rect(3) - p.s_rect(1))/2, (p.s_rect(4) - p.s_rect(2))/2];

    Priority(MaxPriority(w)); % give the current window max priority

    % test the refesh properties of the display
    p.hz = Screen('NominalFrameRate', w); % get refresh rate in Hz
    p.ifi = Screen('GetFlipInterval', w);   % inter-frame-time
    p.fps = round(1/p.ifi);                 % frames per second
    if p.fps == 0                           % if fps does not register, then set the fps based on ifi
        p.fps = 1/p.ifi;
    end


    % compute ppd (pixel per degree) from viewing distance, height
    p.ppd = 0.5*(p.s_rect(4) - p.s_rect(2)) / atan2d(p.scr_height/2, p.viewing_distance);
    % for p.s_rect it is [left, top, right, bottom] --> [1, 2, 3, 4]

    % store center point
    [center_point(1), center_point(2)] = RectCenter(p.s_rect);
    center_pointX = center_point(1);
    center_pointY = center_point(2);


    %----Keyboard stuff--------------------------------------------------------
    KbCheck([GetKeyboardIndices()]);
    KbName('UnifyKeyNames'); % added for key standardization Windows compatibility
    p.horizontalKey = KbName('z');
    p.verticalKey = KbName('/?');
    p.keys = [KbName('z'),KbName('/?')]; % 1 = horizontal; 2 = vertical
    p.space = KbName('space');
    p.escape = KbName('escape');
    p.start = KbName('5%');


    ListenChar(1); % change to 2 when I want to disable CTRL+C from stopping experiment


    %% Screen and Stimuli Info

    % font stuff
    p.fontSize = 24;
    p.fontName = 'ARIAL';
    p.textColor = [0 0 0];

    % aperture
    p.aperture_size = 9.15; % radius from fixation (for full gray aperture)

    % array stimuli
    p.stim_sizeDeg = 2.5; % degrees
    p.stim_sizePix = p.stim_sizeDeg*p.ppd; % Size of presented stimulus; SEP: in pixels
    p.stim_eccDeg = 5; % degrees
    p.setSize = 8;

    % define the size of presented wheel and stimuli based on defined values - Li et al.
    stimRect = CenterRect([0 0 p.stim_sizePix p.stim_sizePix], p.s_rect);

    % lines inside array - anywhere from 1:3, 1:2 or 3:4 ratio
    p.line_lengthDeg = .6; % degrees; ratio of .4-.7 would be length .56-.98
    p.line_widthDeg = .08; % degrees

    % fixation cross
    p.cross_sizeDeg = 0.25; % degrees
    p.cross_widthDeg = .04; % degrees

    % cue arcs
    p.arc_widthDeg = 0.08; % degrees
    p.cue_distanceDeg = .8; % degrees
    p.right_arc = 0;
    p.top_arc = 270;
    p.left_arc = 180;
    p.bottom_arc = 90;


    % COLORS
    p.colors_file = load('lab_colors.mat'); % loading CIE Lab colors

    p.aperture_color = p.colors_file.apertureRGB255; % light gray from Lab generated colors
    p.fix_color = [80 80 80]; % dark gray
    p.bg_color = [0 0 0]; % black
    p.cue_color = [255 255 255]; % cue arrow is white here
    p.n_cue_color = [0 0 0]; % neutral arrows are black here
    p.correct_color = [0 255 0];
    p.incorrect_color = [255 0 0];

    % Array colors
    % generated in generate_LabColors.m
    filteredcolormatrix = p.colors_file.rgbCodes255;
    nColors = size(filteredcolormatrix,1);
    oppcolormatrix = circshift(filteredcolormatrix, nColors/2, 1); % need the 1 to avoid issues with starting point being 0 when indexing

    % shape
    targShape = randi(360); % random number
    distShape = mod(targShape + 180 - 1, 360) + 1; % take number 180 degrees away on 360 circle


    %% Fixation, Cues, and Stimuli Locations

    % aperture
    rim_rect = CenterRect([0 0 p.aperture_size*1.98 p.aperture_size*1.98]*p.ppd, p.s_rect);

    % fixation cross location points - pixels
    p.fix_cross = [center_pointX - p.ppd*p.cross_sizeDeg/2, center_pointX + p.ppd*p.cross_sizeDeg/2, center_pointX, center_pointX; center_pointY, center_pointY, center_pointY - p.ppd*p.cross_sizeDeg/2, center_pointY + p.ppd*p.cross_sizeDeg/2];

    % Create arc rect
    p.arc_radius = p.ppd * p.cue_distanceDeg;
    p.arc_rect = CenterRectOnPoint([0 0 p.arc_radius*2 p.arc_radius*2], center_pointX, center_pointY);

    % locations
    % Get item locations (points which we will later center stimuli on)
    p.angleOffset = 22.5; % included this so items are not along y-axis
    p.angles = linspace(p.angleOffset, 360 - p.angleOffset, p.setSize); % polar coordinates automatically has positive x-axis as 0


    % TCS NOTE: when we flip to 0 as +x, need to change to cos, sin - CHANGED -- % original is sind then cosd
    p.coords = [cosd(p.angles)', -sind(p.angles)'] .* (p.ppd*p.stim_eccDeg) + repmat(center_point, p.setSize, 1); % finds center points for stimuli in array to later use to draw stimuli on - in cartesian coordinates
    p.rects = [p.coords(:, 1) - p.stim_sizePix, p.coords(:, 2) - p.stim_sizePix, p.coords(:, 1) + p.stim_sizePix, p.coords(:, 2) + p.stim_sizePix]; % for shape version


    %% Allocate Space to Save Data

    p.cue_side = NaN(p.n_trials, 1); % (1 = right; 2 = top; 3 = left; 4 = bottom; 0 = neutral) -- to use when drawing

    p.trial_colors = zeros(p.n_trials, p.setSize, 3); % updated to create 3rd dimension for RGB by page - color array to use when drawing
    p.tCol = NaN(p.n_trials, 3); % RGB color of target
    p.dCol = NaN(p.n_trials, 3); % RGB color of distractor - may not need but good to have
    p.NSdCol = NaN(p.n_trials, 3); % RGB color of non-singleton distractors - may not need but good to have

    p.item_shapes = NaN(p.n_trials, p.setSize); % shape array to use when drawing - LOOKS GOOD IN MATRIX BUT NOT WORKING PROPERLY IN TRIAL LOOP
    p.tShape = NaN(p.n_trials, 1); % target shape (diamond = 1, circle = 2)
    p.dShape = NaN(p.n_trials, 1); % singleton distractor shape (diamond = 1, circle = 2)
    p.NSdShape = NaN(p.n_trials, 1); % nonsingleton distractor shape (diamond = 1, circle = 2)

    p.item_lines = NaN(p.n_trials, p.setSize); % lines array to use when drawing (1 = horizontal; 2 = vertical) - CHECK TO MAKE SURE WORKING PROPERLY
    p.tLine = NaN(p.n_trials, 1); % line orientation of target
    p.dLine = NaN(p.n_trials, 1); % line orientation of singleton distractor

    %% General Experiment Structure

    % loop over trials
    for tt = 1:p.n_trials

        % stimuli array locations
        allLocs = 1:p.setSize;

        tLoc = p.conditions(tt,4);
        dLoc = p.conditions(tt,5);
        ntLocs = allLocs(~ismember(allLocs, [tLoc, dLoc]));

        % distractor present/absent
        if p.conditions(tt, 2) == 0
            distPres = 0;
        else
            distPres = 1;
        end

        randCol = randi(nColors); % random index
        tColor = filteredcolormatrix(randCol, :); % random first color for target
        dColor = oppcolormatrix(randCol, :); % second color exact opposite of first color (first color + 180) -- singleton color

        % non-singleton distractor color
        if p.targetType == 1 % target type is shape so this needs to be the same as the target because the distractor is a different color
            NSdColor = tColor;
        else
            NSdColor = dColor; % target type is color so this needs to be the same as the singleton distractor (which is a different shape)
        end

        if p.targetType == 1 % when the target is shape and distractor color
            p.trial_colors(tt, :, :) = repmat(tColor,  p.setSize,1); % make all target color
            if distPres == 1 % if there is a distractor
                p.trial_colors(tt, dLoc, :) = dColor; % make the distractor a different color
            end
        else % when the target is color and the distractor shape
            p.trial_colors(tt, :, :) = repmat(dColor, p.setSize ,1); % make all distractor color
            p.trial_colors(tt, tLoc, :) = tColor; % except the target location should be the target color
        end


        % shape
        targShape = randi(360); % random number
        distShape = mod(targShape + 180 - 1, 360) + 1; % take number 180 degrees away on 360 circle

        % target is unique shape
        if p.targetType == 1 % when the target is a unique shape (target type = 1) and the distractor is a unique color
            item_shapes = repmat(distShape, 1, p.setSize);
            item_shapes(tLoc) = targShape;

            % target is unique color
        else % when the target is a unique color and the distractor is a unique shape (target type = 2)
            item_shapes = repmat(targShape, 1, p.setSize);
            if distPres == 1 % if there is a distractor
                item_shapes(dLoc) = distShape;
            end
        end

        % lines
        item_lines = randi(1:2, [1, p.setSize]); % randomly decide if horizontal or vertical (all lines) -- (1 = horizontal; 2 = vertical)


        % save variables for each trial
        % cue side (to reference when drawing)
        p.cue_side(tt) = p.conditions(tt,3); % (1 = right; 2 =  left)

        % colors of array items
        p.tCol(tt, :) = tColor;
        p.dCol(tt, :) = dColor;
        p.NSdCol(tt, :) = NSdColor;

        % shapes of array items
        p.item_shapes(tt, :) = item_shapes;
        p.tShape(tt) = targShape;
        p.dShape(tt) = distShape;

        % line orientation of array items
        p.item_lines(tt, :) = item_lines;
        p.tLine(tt) = item_lines(tLoc);
        if distPres == 1 % if there is a distractor
            p.dLine(tt) = item_lines(dLoc); % save distractor line orientation
        else
            p.dLine(tt) = NaN; % NaN at distractor location for line
        end

    end

    % creating textures prior to experiment
    for tt = 1:p.n_trials
        for ii = 1:p.setSize
            % presents jpeg using psychtoolbox - from Li et al.
            shapenum = sprintf('VCS_%d.jpg', p.item_shapes(tt,ii));
            I = imread(shapenum);

            % need to downsample rgb image into a binary format for easy mask creation
            grayImage = rgb2gray(I);

            % unfamiliar with the specifics of this algorithm, but this is a method in
            % where black and white contrast is detected and then used to detect edges
            binaryEdgeImage = edge(grayImage,'Canny');

            % honestly, not 100% sure what is computed w/ this function, but we will
            % eventually extract the x/y positions corresponding to the edges detected
            % w/ the algorithm (thisBound{1})
            thisBound = bwboundaries(binaryEdgeImage);
            thisBound = thisBound{1};
            y = thisBound(:,2);
            x = thisBound(:,1);

            % using the x/y positions from thisBound, we can now extract the inside of
            % the object using poly2mask, and place it inside an image matching the
            % original png file size (binaryEdgeImage)
            mask = poly2mask(y,x,size(binaryEdgeImage,1),size(binaryEdgeImage,2));

            tCol = squeeze(p.trial_colors(tt, ii, :));

            % generating new images based on mask
            [M N] = size(mask);
            modI = zeros(M,N,4,'uint8');
            % splitting rgb channels of original image
            modI(:,:,1) = uint8(mask) * tCol(1) + uint8(~mask) * p.aperture_color(1);
            modI(:,:,2) = uint8(mask) * tCol(2) + uint8(~mask) * p.aperture_color(2);
            modI(:,:,3) = uint8(mask) * tCol(3) + uint8(~mask) * p.aperture_color(3);
            modI(:,:,4) = uint8(mask) * 255     + uint8(~mask) * 0;

            newImg = imresize(modI, [p.stim_sizePix p.stim_sizePix]);
            p.textures{tt, ii} = Screen('MakeTexture', w, newImg);


        end % end of ii
    end % end of tt

    %% Timing and response set-up

    % TIMING (seconds)
    % each trial we:
    % - start fix - 1s
    % - cue - .5s
    % - blank - .5s
    % - stimulus array - 2s
    % - ITI - 1-3s*.75

    p.start_dur = 1;
    p.start_durframes = p.fps*p.start_dur;

    p.cue_dur = .5 ;
    p.cue_durframes = p.fps*p.cue_dur;

    p.isi = repmat(.5, 1, p.n_trials);
    p.isi_frames = p.fps*p.isi;

    if p.practice == 1
        p.search_dur = 4;
    else
        p.search_dur = 2;
    end
    p.search_durframes = p.fps*p.search_dur;

    iti_vals = repmat([1 2 3 4], 1, p.n_trials/4)*0.75; % ok for 48 trials
    p.itis = Shuffle(iti_vals)';
    p.itis_frames = p.fps*p.itis;

    p.feedback_time = 10;
    p.feedback_timeframes = p.fps*p.feedback_time;

    % for practice block feedback per trial
    p.trialfeed_dur = 1;
    p.trialfeed_durframes = p.fps*p.trialfeed_dur;

    % experiment duration
    p.expect_trialDur = p.cue_dur + p.isi + p.search_dur + mean(p.itis);
    p.expect_expDur = p.start_dur + p.n_trials * (p.cue_dur + p.isi + p.search_dur) + sum(p.itis) + p.feedback_time; % include feedback time given at the end?



    % response key timing
    t.expt_start = NaN;
    t.trial_start = NaN(p.n_trials, 1);
    t.trial_end = NaN(p.n_trials, 1);
    t.cue_start = NaN(p.n_trials, 1);
    t.cue_end = NaN(p.n_trials, 1);
    t.isi_start = NaN(p.n_trials, 1);
    t.isi_end = NaN(p.n_trials, 1);
    t.stim_start = NaN(p.n_trials, 1);
    t.stim_end = NaN(p.n_trials, 1);
    t.iti_start = NaN(p.n_trials, 1);
    t.iti_end = NaN(p.n_trials, 1);
    t.expt_end = NaN;


    % response time
    p.rt = NaN(p.n_trials, 1);
    % accuracy of response
    p.correct = NaN(p.n_trials, 1);
    % did they press a key at all?
    p.response_made = NaN(p.n_trials, 1); % (0 = no; 1 = yes)
    % what key did they press?
    p.response_key = NaN(p.n_trials, 1); % (1 = horizontal; 2 = vertical; 0 = no response)


    %% Eye tracking
    % turn on eyetracker (hello eyetracker!)
    if p.eye_tracking == 1


        el=EyelinkInitDefaults(w);

        el.backgroundcolour=p.bg_color(1);  % TODO: fix this?
        el.calibrationtargetcolour=p.fix_color(1);
        %el.calibrationtargetwidth=1;
        el.msgfontcolour=p.fix_color(1);
        p.foregroundcolour=p.fix_color(1);

        EyelinkUpdateDefaults(el);


        Eyelink('Initialize','PsychEyelinkDispatchCallback') % initialises the eyetracker

        % SCANNER: right eye!!!!!! TODO: script this, record output...
        Eyelink('command','calibration_type=HV5'); % updating number of callibration dots
        Eyelink('command','link_sample_data=LEFT,RIGHT,GAZE,AREA');% (,GAZERES,HREF,PUPIL,STATUS,INPUT');
        Eyelink('command', 'sample_rate=500');
        Eyelink('command','screen_pixel_coords=%ld %ld %ld %ld', 0, 0, p.s_rect(3)-1,p.s_rect(4)-1);
        Eyelink('message', 'DISPLAY_COORDS %ld %ld %ld %ld', 0, 0, p.s_rect(3)-1,p.s_rect(4)-1);
        Eyelink('command','file_event_filter = LEFT,RIGHT,FIXATION,SACCADE,BLINK,MESSAGE,BUTTON');
        Eyelink('command','file_sample_data = LEFT,RIGHT,GAZE,AREA,GAZERES,STATUS');


        % make sure that we get gaze data from the Eyelink

        %------ calibrate the eye tracker --------
        EyelinkDoTrackerSetup(el);
        Eyelink('openfile',p.et_fn);

    end
    %% Start of simuli presentation

    % start - press 5 to start
    % draw aperture
    Screen('FillRect', w, 0); %background color
    Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
    Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]); % fixation cross

    Screen('Flip', w);

    % WAIT TO START SCANNER
    resp = 0;
    while resp == 0
        [resp, ~] = checkForResp(p.start, p.escape);
        if resp == -1
            Screen('LoadNormalizedGammaTable', w, orig_gt);
            Screen('CloseAll');
            fprintf('ESC pressed before start of experiment\n');
            ShowCursor;
            if p.eye_tracking == 1
                Eyelink('ShutDown');
            end
            return;
        end
    end
    clear resp;


    % first fixation - start of experiment
    Screen('FillRect', w, 0); % background color
    Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
    Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]); % fixation cross

    Screen('Flip', w);

    t.expt_start = GetSecs;

    if p.eye_tracking == 1
        Eyelink('Message','xDAT %i', 101); % 101 = experiment start (5 is pushed and start fixation starts)
        Eyelink('StartRecording'); % make 1 big edf file (save time)
    end

    resp = 0;
    while (GetSecs - t.expt_start) < p.start_dur
        [resp, ~] = checkForResp([], p.escape);
        if resp == -1
            Screen('LoadNormalizedGammaTable', w, orig_gt);
            Screen('CloseAll');
            fprintf('ESC pressesd during start time\n');
            ShowCursor;
            if p.eye_tracking == 1
                Eyelink('ShutDown');
            end
            return;
        end
    end


    %% TRIAL LOOP

    % p.conditions will be n_trials x # cols
    % - col 1: attn cond (1 = valid cue; 2 = neutral cue)
    % - col 2: dist cond (0 = absent; 1 = in window; 2 = out window [for valid trials only])

    % Eyelink:
    % 101 = experiment start (5 is pushed and start fixation starts)
    % 1 = trial start
    % 2 = cue start
    % 3 = search array start
    % 4 = iti start
    % 202 = experiment end


    %% Practice Block

    if p.practice == 1


        for tt = 1:p.n_trials

            t.trial_start(tt) = GetSecs;

            if p.eye_tracking == 1
                Eyelink('Message','xDAT %i', 1); % 1 = trial start
                Eyelink('command', 'record_status_message "Trial %d of %d"', tt, p.n_trials);
            end
            % fprintf('TRIAL %i\nConditions: %i, %i\n\n\n',tt,p.conditions(tt,1),p.conditions(tt,2)); % this prints conditions in command window while running
            fprintf('TRIAL %i\nConditions: %i, %i\nTarget Location: %i\n\n\n', tt, p.conditions(tt,1), p.conditions(tt,2), p.conditions(tt,4));

            % cue
            for cc = 1:p.cue_durframes

                Screen('FillRect', w, 0); %background color
                Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
                Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]); % fixation cross
                Screen('FrameArc', w, p.n_cue_color, p.arc_rect, 0, 360, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd); % all black cues

                % (1 = right; 2 = top; 3 = left; 4 = bottom; 0 = neutral)
                if p.cue_side(tt) == 1 & p.conditions(tt,1) == 1 % valid right cue
                    Screen('FrameArc', w, p.cue_color, p.arc_rect, p.right_arc, 180, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd);
                    Screen('FrameArc', w, p.n_cue_color, p.arc_rect, p.left_arc, 180, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd);

                elseif p.cue_side(tt) == 2 & p.conditions(tt,1) == 1  % valid left cue

                    Screen('FrameArc', w, p.cue_color, p.arc_rect, p.left_arc, 180, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd);
                    Screen('FrameArc', w, p.n_cue_color, p.arc_rect, p.right_arc, 180, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd);

                else
                    Screen('FrameArc', w, p.cue_color, p.arc_rect, 0, 360, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd); % neutral cue
                end
                Screen('Flip', w);

                if cc == 1
                    t.cue_start(tt) = GetSecs;
                end

                if p.eye_tracking == 1
                    Eyelink('Message','xDAT %i', 2); % 2 = cue start
                end

                resp = 0;
                [resp, timeStamp] = checkForResp(p.keys, p.escape);
                if resp == -1
                    Screen('LoadNormalizedGammaTable', w, orig_gt);
                    Screen('CloseAll');
                    fprintf('ESC pressed during cue\n');
                    ShowCursor;
                    if p.eye_tracking == 1
                        Eyelink('ShutDown');
                    end
                    return;
                end

                if cc == p.cue_durframes
                    t.cue_end(tt) = GetSecs;
                end

            end % end of cue loop

            for ss = 1:p.isi_frames(tt)
                Screen('FillRect', w, 0); % background color
                Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
                Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]); % fixation cross
                Screen('Flip', w);

                t.isi_start(tt) = GetSecs;

                if p.eye_tracking == 1
                    Eyelink('Message','xDAT %i', 3); % 3 = isi start
                end

                resp = 0;
                [resp, timeStamp] = checkForResp(p.keys, p.escape);
                if resp == -1
                    Screen('LoadNormalizedGammaTable', w, orig_gt);
                    Screen('CloseAll');
                    fprintf('ESC pressed during iti\n');
                    ShowCursor;
                    if p.eye_tracking == 1
                        Eyelink('ShutDown');
                    end
                    return;
                end

                if ss == p.isi_frames(tt)
                    t.isi_end(tt) = GetSecs;
                end

            end % end of isi loop



            % search array
            for aa = 1:p.search_durframes


                Screen('FillRect', w, 0); %background color
                Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
                % fixation cross
                Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]);

                % array items shape and color
                for ii = 1:p.setSize
                    % show stimulus
                    Screen('DrawTexture', w, p.textures{tt, ii}, [], p.rects(ii, :)');

                    % horizontal or vertical line inside
                    if p.item_lines(tt, ii) == 1 % horizontal
                        c = p.coords(ii, :);
                        Screen('DrawLine', w, p.n_cue_color, c(:, 1) - p.line_lengthDeg*p.ppd, c(:, 2), c(:, 1) + p.line_lengthDeg*p.ppd, c(:, 2), p.line_widthDeg * p.ppd);
                    else
                        c = p.coords(ii, :);
                        Screen('DrawLine', w, p.n_cue_color, c(:, 1), c(:,2) - p.line_lengthDeg*p.ppd, c(:, 1) , c(:, 2) + p.line_lengthDeg*p.ppd, p.line_widthDeg * p.ppd);
                    end
                end % end of set size loop

                Screen('Flip', w);

                % t.stim_start(tt) = GetSecs;
                if aa == 1
                    t.stim_start(tt) = GetSecs;
                end

                if p.eye_tracking == 1
                    Eyelink('Message','xDAT %i', 4); % 4 = search array start
                end


                % response information
                resp = 0;
                [resp, timeStamp] = checkForResp(p.keys, p.escape);

                % if the current time of the trial is greater than or equal to stim duration and there is no response, record the response as 0
                if GetSecs - t.stim_start(tt) >= p.search_durframes/p.ifi && resp == 0
                    p.response_key(tt) = 0; % no response
                    break;
                end

                % check if there was a valid response/key press (and no previous response/key press) and if so, record that response and save the RT of that response
                if resp && find(p.keys == resp) && isnan(p.response_key(tt)) % was the resp the horizontal or vertical key pressed and there is currently no response
                    p.response_key(tt) = find(p.keys == resp); % records which key was pressed (FIRST response is that recorded)
                    p.rt(tt) = timeStamp - t.stim_start(tt); % RT of first response
                end

                % record whether there was a response at all
                if p.response_key(tt) == 0 || isnan(p.response_key(tt))
                    p.response_made(tt) = 0; % no response made
                else
                    p.response_made(tt) = 1; % response made
                end

                % accuracy information
                % record whether response was correct
                if p.response_key(tt) == p.tLine(tt) % (1 = horizontal; 2 = vertical)
                    p.correct(tt) = 1; % correct
                else
                    p.correct(tt) = 0; % incorrect
                end


                if resp == -1
                    Screen('LoadNormalizedGammaTable', w, orig_gt);
                    Screen('CloseAll');
                    fprintf('ESC pressed during stimulus array\n');
                    ShowCursor;
                    return;
                    if p.eye_tracking == 1
                        Eyelink('ShutDown');
                    end
                    return;
                elseif resp && find(p.keys == resp) % go to next trial if valid response key was pressed
                    break;
                end


                if aa == p.search_durframes || resp ~= 0
                    t.stim_end(tt) = GetSecs;
                end

            end % end of search array loop

            t.trial_end(tt) = GetSecs;


            % print in command window the trial number and whether the trial was correct
            if p.correct(tt) == 1
                fprintf('Trial %d correct.\n', tt);
            else
                fprintf('Trial %d incorrect.\n', tt);
            end
            % trial by trial feedback
            for ff = 1:p.trialfeed_durframes
                Screen('FillRect', w, 0); % background color
                Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture

                if p.correct(tt) == 1 % if correct
                    Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.correct_color]); % fixation cross
                else % if incorrect
                    Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.incorrect_color]); % fixation cross
                end
                Screen('Flip', w);

                if ff == 1
                    feed.start(tt) = GetSecs;
                end

                if p.eye_tracking == 1
                    Eyelink('Message','xDAT %i', 666); % 666 = trial by trial feedback start
                end

                resp = 0;
                [resp, timeStamp] = checkForResp(p.keys, p.escape);
                if resp == -1
                    Screen('LoadNormalizedGammaTable', w, orig_gt);
                    Screen('CloseAll');
                    fprintf('ESC pressed during feedback\n');
                    ShowCursor;
                    if p.eye_tracking == 1
                        Eyelink('ShutDown');
                    end
                    return;
                end


                if ff == p.trialfeed_durframes
                    feed.end(tt) = GetSecs;
                end

            end % end of feedback loop

            for ii = 1:p.itis_frames(tt)
                Screen('FillRect', w, 0); % background color
                Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
                Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]); % fixation cross
                Screen('Flip', w);

                t.iti_start(tt) = GetSecs;

                if p.eye_tracking == 1
                    Eyelink('Message','xDAT %i', 5); % 5 = iti start
                end

                resp = 0;
                [resp, timeStamp] = checkForResp(p.keys, p.escape);
                if resp == -1
                    Screen('LoadNormalizedGammaTable', w, orig_gt);
                    Screen('CloseAll');
                    fprintf('ESC pressed during iti\n');
                    ShowCursor;
                    if p.eye_tracking == 1
                        Eyelink('ShutDown');
                    end
                    return;
                end

                if ii == p.itis_frames(tt)
                    t.iti_end(tt) = GetSecs;
                end

            end % end of iti loop

        end % end of trial loop


        t.expt_end = GetSecs;

        % save
        save(p.fn, 'p', 't');

        % feedback
        % Default font stuff (for post-experiment)
        Screen('TextSize',  w, p.fontSize);
        Screen('TextStyle', w, 1);
        Screen('TextFont',  w, p.fontName);
        Screen('TextColor', w, p.textColor);

        % feedback
        for cc = 1:p.n_trials
            p.accuracy(cc) = nansum(p.correct(cc)) / sum(p.correct(cc) >= 0); % proportion of correct responses out of ALL trials (1 = correct; 0 = incorrect (valid but wrong) OR no response (not valid or no key press at all))
            p.misses(cc) = nansum(p.correct(cc) == 0); % miss can be no response or incorrect response
        end

        % all trials
        p.feedback(1) = nanmean(p.accuracy)*100;
        p.feedback(2) = nansum(p.misses);

        feedbacktxt = sprintf('Accuracy: %.02f%%, Missed Responses: %.02f',p.feedback(1), p.feedback(2)); % should include missed responses eventually

        % draw aperture
        Screen('FillRect', w, 0); %background color
        Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
        DrawFormattedText(w, feedbacktxt, 'center', center(2)-3*p.ppd, p.textColor);

        Screen('Flip',w);

        if p.eye_tracking == 1
            Eyelink('StopRecording');
            Eyelink('ReceiveFile',[p.et_fn '.edf'],[p.et_fn '.edf']);

            p.eyedatafile_renamed = [p.fn(1:(end-3)) 'edf'];
            movefile([p.et_fn '.edf'],p.eyedatafile_renamed);

            Eyelink('ShutDown');
        end

        resp = 0;
        fprintf('waiting for final space\n');
        while resp == 0
            [resp, ~] = checkForResp(KbName('space'),  p.escape);
            if resp == -1
                Screen('LoadNormalizedGammaTable', w, orig_gt);
                Screen('CloseAll');
                fprintf('ESC pressed during feedback time\n');
                ShowCursor;
                return;
            end
        end

        clear resp ;

        %% Experimental Block

    else
        for tt = 1:p.n_trials

            t.trial_start(tt) = GetSecs;

            if p.eye_tracking == 1
                Eyelink('Message','xDAT %i', 1); % 1 = trial start
                Eyelink('command', 'record_status_message "Trial %d of %d"', tt, p.n_trials);
            end

            % fprintf('TRIAL %i\nConditions: %i, %i\n\n\n',tt,p.conditions(tt,1),p.conditions(tt,2)); % this prints conditions in command window while running
            fprintf('TRIAL %i\nConditions: %i, %i\nTarget Location: %i\n\n\n', tt, p.conditions(tt,1), p.conditions(tt,2), p.conditions(tt,4));

            % cue
            for cc = 1:p.cue_durframes

                Screen('FillRect', w, 0); %background color
                Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
                Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]); % fixation cross
                Screen('FrameArc', w, p.n_cue_color, p.arc_rect, 0, 360, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd); % all black cues


                % (1 = right; 2 = top; 3 = left; 4 = bottom; 0 = neutral)
                if p.cue_side(tt) == 1 & p.conditions(tt,1) == 1 % valid right cue
                    Screen('FrameArc', w, p.cue_color, p.arc_rect, p.right_arc, 180, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd);
                    Screen('FrameArc', w, p.n_cue_color, p.arc_rect, p.left_arc, 180, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd);

                elseif p.cue_side(tt) == 2 & p.conditions(tt,1) == 1 % valid left cue
                    Screen('FrameArc', w, p.cue_color, p.arc_rect, p.left_arc, 180, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd);
                    Screen('FrameArc', w, p.n_cue_color, p.arc_rect, p.right_arc, 180, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd);

                else
                    Screen('FrameArc', w, p.cue_color, p.arc_rect, 0, 360, p.arc_widthDeg * p.ppd, p.arc_widthDeg * p.ppd); % neutral cue
                end
                Screen('Flip', w);

                % t.cue_start(tt) = GetSecs;
                if cc == 1
                    t.cue_start(tt) = GetSecs;
                end

                if p.eye_tracking == 1
                    Eyelink('Message','xDAT %i', 2); % 2 = cue start
                end

                resp = 0;
                [resp, timeStamp] = checkForResp(p.keys, p.escape);
                if resp == -1
                    Screen('LoadNormalizedGammaTable', w, orig_gt);
                    Screen('CloseAll');
                    fprintf('ESC pressed during cue\n');
                    ShowCursor;
                    if p.eye_tracking == 1
                        Eyelink('ShutDown');
                    end
                    return;
                end


                if cc == p.cue_durframes
                    t.cue_end(tt) = GetSecs;
                end

            end % end of cue loop

            for ss = 1:p.isi_frames(tt)
                Screen('FillRect', w, 0); % background color
                Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
                Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]); % fixation cross
                Screen('Flip', w);

                t.isi_start(tt) = GetSecs;

                if p.eye_tracking == 1
                    Eyelink('Message','xDAT %i', 3); % 3 = isi start
                end

                resp = 0;
                [resp, timeStamp] = checkForResp(p.keys, p.escape);
                if resp == -1
                    Screen('LoadNormalizedGammaTable', w, orig_gt);
                    Screen('CloseAll');
                    fprintf('ESC pressed during iti\n');
                    ShowCursor;
                    if p.eye_tracking == 1
                        Eyelink('ShutDown');
                    end
                    return;
                end

                if ss == p.isi_frames(tt)
                    t.isi_end(tt) = GetSecs;
                end

            end % end of isi loop


            % search array
            for aa = 1:p.search_durframes


                Screen('FillRect', w, 0); %background color
                Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
                % fixation cross
                Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]);

                % array items shape and color
                for ii = 1:p.setSize
                    % show stimulus
                    Screen('DrawTexture', w, p.textures{tt, ii}, [], p.rects(ii, :)');

                    % horizontal or vertical line inside
                    if p.item_lines(tt, ii) == 1 % horizontal
                        c = p.coords(ii, :);
                        Screen('DrawLine', w, p.n_cue_color, c(:, 1) - p.line_lengthDeg*p.ppd, c(:, 2), c(:, 1) + p.line_lengthDeg*p.ppd, c(:, 2), p.line_widthDeg * p.ppd);
                    else
                        c = p.coords(ii, :);
                        Screen('DrawLine', w, p.n_cue_color, c(:, 1), c(:,2) - p.line_lengthDeg*p.ppd, c(:, 1) , c(:, 2) + p.line_lengthDeg*p.ppd, p.line_widthDeg * p.ppd);
                    end
                end % end of set size loop

                Screen('Flip', w);

                % t.stim_start(tt) = GetSecs;
                if aa == 1
                    t.stim_start(tt) = GetSecs;
                end

                if p.eye_tracking == 1
                    Eyelink('Message','xDAT %i', 4); % 4 = search array start
                end


                % response information
                resp = 0;
                [resp, timeStamp] = checkForResp(p.keys, p.escape);

                % if the current time of the trial is greater than or equal to stim duration and there is no response, record the response as 0
                if GetSecs - t.stim_start(tt) >= p.search_durframes/p.ifi && resp == 0
                    p.response_key(tt) = 0; % no response
                    break;
                end

                % check if there was a valid response/key press (and no previous response/key press) and if so, record that response and save the RT of that response
                if resp && find(p.keys == resp) && isnan(p.response_key(tt)) % was the resp the horizontal or vertical key pressed and there is currently no response
                    p.response_key(tt) = find(p.keys == resp); % records which key was pressed (FIRST response is that recorded)
                    p.rt(tt) = timeStamp - t.stim_start(tt); % RT of first response
                end

                % record whether there was a response at all
                if p.response_key(tt) == 0 || isnan(p.response_key(tt))
                    p.response_made(tt) = 0; % no response made
                else
                    p.response_made(tt) = 1; % response made
                end

                % accuracy information
                % record whether response was correct
                if p.response_key(tt) == p.tLine(tt) % (1 = horizontal; 2 = vertical)
                    p.correct(tt) = 1; % correct
                else
                    p.correct(tt) = 0; % incorrect
                end


                if resp == -1
                    Screen('LoadNormalizedGammaTable', w, orig_gt);
                    Screen('CloseAll');
                    fprintf('ESC pressed during stimulus array\n');
                    ShowCursor;
                    return;
                    if p.eye_tracking == 1
                        Eyelink('ShutDown');
                    end
                    return;
                elseif resp && find(p.keys == resp) % go to next trial if valid response key was pressed
                    break;
                end


                if aa == p.search_durframes || resp ~= 0
                    t.stim_end(tt) = GetSecs;
                end

            end % end of search array loop


            t.trial_end(tt) = GetSecs;

            for ii = 1:p.itis_frames(tt)
                Screen('FillRect', w, 0); % background color
                Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
                Screen('DrawLines', w, p.fix_cross, [p.cross_widthDeg * p.ppd], [p.fix_color]); % fixation cross
                Screen('Flip', w);

                t.iti_start = GetSecs;

                if p.eye_tracking == 1
                    Eyelink('Message','xDAT %i', 5); % 5 = iti start
                end

                resp = 0;
                [resp, timeStamp] = checkForResp(p.keys, p.escape);
                if resp == -1
                    Screen('LoadNormalizedGammaTable', w, orig_gt);
                    Screen('CloseAll');
                    fprintf('ESC pressed during iti\n');
                    ShowCursor;
                    if p.eye_tracking == 1
                        Eyelink('ShutDown');
                    end
                    return;
                end

                if ii == p.itis_frames(tt)
                    t.iti_end(tt) = GetSecs;
                end
            end % end of iti loop


        end % end of trial loop


        t.expt_end = GetSecs;

        if p.eye_tracking == 1
            Eyelink('Message','xDAT %i', 202); % 202 = experiment end
        end

        % save
        save(p.fn, 'p', 't');

        % feedback
        % Default font stuff (for post-experiment)
        Screen('TextSize',  w, p.fontSize);
        Screen('TextStyle', w, 1);
        Screen('TextFont',  w, p.fontName);
        Screen('TextColor', w, p.textColor);


        % feedback
        for cc = 1:p.n_trials
            p.accuracy(cc) = nansum(p.correct(cc)) / sum(p.correct(cc) >= 0); % proportion of correct responses out of ALL trials (1 = correct; 0 = incorrect (valid but wrong) OR no response (not valid or no key press at all))
            p.misses(cc) = nansum(p.correct(cc) == 0); % miss can be no response or incorrect response
        end

        % all trials
        p.feedback(1) = nanmean(p.accuracy)*100;
        p.feedback(2) = nansum(p.misses);

        feedbacktxt = sprintf('Accuracy: %.02f%%, Missed Responses: %.02f',p.feedback(1), p.feedback(2)); % should include missed responses eventually

        % draw aperture and feedback
        Screen('FillRect', w, 0); %background color
        Screen('FillOval', w, p.aperture_color, rim_rect); % color fill of aperture
        DrawFormattedText(w, feedbacktxt, 'center', center(2)-3*p.ppd, p.textColor);

        Screen('Flip',w);



        if p.eye_tracking == 1
            Eyelink('StopRecording');
            Eyelink('ReceiveFile',[p.et_fn '.edf'],[p.et_fn '.edf']);

            p.eyedatafile_renamed = [p.fn(1:(end-3)) 'edf'];
            movefile([p.et_fn '.edf'],p.eyedatafile_renamed);

            Eyelink('ShutDown');
        end

        resp = 0;
        fprintf('waiting for final space\n');
        while resp == 0
            [resp, ~] = checkForResp(KbName('space'),  p.escape);
            if resp == -1
                Screen('LoadNormalizedGammaTable', w, orig_gt);
                Screen('CloseAll');
                fprintf('ESC pressed during feedback time\n');
                ShowCursor;
                return;
            end
        end
    end % end of if practice loop

    clear resp ;

    % save
    save(p.fn, 'p', 't');

    KbWait; % this is a command that stops the code until the user presses a keyboard key
    Screen('CloseAll');
    ShowCursor;

catch
    Screen('CloseAll')
    rethrow(lasterror)
end


% duration
p.actual_expDur = t.expt_end - t.expt_start; % should be very close to p.expect_expDur - include feedback time?
Screen('LoadNormalizedGammaTable', w, orig_gt);
Screen('CloseAll')



%% Functions

% Response Function
function [resp, ts] = checkForResp(possResp, escapeKey)
% queries the keyboard to see if a legit response was made
% returns the response and the timestamp
resp = 0;
ts = nan;
[keyIsDown, secs, keyCode] = KbCheck(-1); % TCS
if sum(keyCode) == 1   % if at least one key was pressed
    keysPressed = find(keyCode);
    % in the case of multiple keypresses, just consider the first one
    if find(keysPressed(1) == possResp)
        resp = find(keyCode);
        ts = secs;
    end
    if keysPressed(1) == escapeKey
        %Screen('CloseAll');
        resp = -1;
    end
end
end

