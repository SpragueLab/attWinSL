% generate_learning_trials.m
%
% 384 trials - 6 blocks of 64 trials
% learning blocks: 3-8

clc;clear

% p.conditions will be n_trials x # cols
% - col 1: attn cond (1 = valid cue; 2 = neutral cue) 75% / 25%
% - col 2: dist cond (0 = absent; 1 = in window; 2 = out window [for valid trials only])
% - col 3: cue direction
% - col 4: target location
% - col 5: distractor location
% - col 6: HPL right
% - col 7: HPL left
% - col 8: block/run number

%% subj info, filenames, etc

p.root = pwd; % assign the current working directory

% get subject info
prompt = {'SubjID', 'Random seed','Target type (1 = shape, 2 = color)'};

s = round(sum(120*clock)); 
default_ans = {'999', num2str(s), '1'};

box = inputdlg(prompt, 'Enter Subject Information...', 1, default_ans);

if numel(box) ~= numel(default_ans)
    return
end

p.subjID = char(box{1});
p.rnd_seed = str2double(box{2});
p.targetType = str2double(box{3});  

rng('default');
rng(p.rnd_seed);

% data folder based on targetType
if p.targetType == 1
    dataFolderName = 'attdataSL';
elseif p.targetType == 2
    dataFolderName = 'attdataSL2';
else
    error('Invalid targetType. Use 1 (shape) or 2 (color).');
end

% make top-level data folder if needed: shape/attdataSL (or attdataSL2)
p.dataRoot = fullfile(p.root, dataFolderName);
if ~isfolder(p.dataRoot)
    mkdir(p.dataRoot);
end

% subject folder: shape/attdataSL/sub999
p.subFolder = ['sub' p.subjID];
p.subDir    = fullfile(p.dataRoot, p.subFolder);
if ~isfolder(p.subDir)
    mkdir(p.subDir);
end

% filenames 
p.date = datestr(now,30);

p.fn_matrix = fullfile(p.subDir, sprintf( ...
    'LearningTrialMatrix_s%s_t%d_%s.mat', p.subjID, p.targetType, p.date));

%% set up
p.conditions = [];

num_Cue = 2;

right_locs = [1 2 7 8];
left_locs = [3 4 5 6];

% randomly select HPL for each side
p.right_high = right_locs(randi(numel(right_locs))); % select a number 1 through length of right_locs (position of value in right_cue_loc)
p.left_high = left_locs(randi(numel(left_locs)));

%% Cued - No distractor 
% attn = 1
% dist = 0
% 144 trials: 72 left; 72 right
% target - 18 per location (per side)

attnCond = 1;
distCond = 0;
distLoc = 0;
targRep = 18;

% create matrix in p.conditions
for ii = 1:num_Cue
    % Determine locations based on cue side
    if ii == 1 % cue right
        targetLocs = right_locs;
    else % cue left
        targetLocs = left_locs;
    end

    nLocs = numel(targetLocs);
    n_trials = targRep*nLocs;

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        repelem(targetLocs(:),targRep),... % target location
        repmat(distLoc,n_trials,1)]; % dist location
end % end of ii

%% Cued - Distractor Inside 
% attn = 1
% dist = 1 (inside)
% 72 trials: 36 left; 36 right
% target - 9 per location (per side)
% dist - 3 & 27

attnCond = 1;
distCond = 1;
targRep = 9;
lowRep = 3;

% Determine target location based on cue side
for ii = 1:num_Cue
    if ii == 1 % cue right
        targetLocs = right_locs(:);
        highLoc = p.right_high;
    else % cue left
        targetLocs = left_locs(:);
        highLoc = p.left_high;
    end
lowLocs = setdiff(targetLocs, highLoc);

    n_trials = targRep*numel(targetLocs);


  tLocs = NaN(n_trials,1);
    dLocs = NaN(n_trials,1);

    row = 1;

    for kk = 1:numel(lowLocs)
        tLocs(row:row+targRep-1) = lowLocs(kk);  
        dLocs(row:row+targRep-1) = highLoc;   
        row = row + targRep;
    end

    distOrder = repmat(lowLocs, lowRep, 1);   
    tLocs(row:row+numel(distOrder)-1) = highLoc; 
    dLocs(row:row+numel(distOrder)-1) = distOrder;
    row = row + numel(distOrder);

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        tLocs, dLocs]; % target and distractor location

end % end of ii

%% Cued - Distractor Outside 
% attn = 1
% dist = 2 (outside)
% 72 trials: 36 left; 36 right
% target - 9 per location (per side)
% dist - 3 & 27

attnCond = 1;
distCond = 2;
targRep = 9;
lowRep = 3;
highRep = 27;

% Determine target location based on cue side
for ii = 1:num_Cue
    if ii == 1 % cue right
        targetLocs = right_locs;
        distLocs = left_locs;
        highLoc = p.left_high;
    else % cue left
        targetLocs = left_locs;
        distLocs = right_locs;
        highLoc = p.right_high;
    end

    % define what other locations are (not HPL)
    lowLocs = setdiff(distLocs(:), highLoc);
    distLocs = [lowLocs(:);highLoc];
    distRep = [repmat(lowRep, numel(lowLocs),1);highRep];

tLocs = repelem(targetLocs(:), targRep);
nLocs = numel(targetLocs);

n_trials = targRep*numel(targetLocs);

dLocs = NaN(n_trials, 1);

    row = 1;
    startOffset = 0;  % rotates which target gets the first assignment each loop through

    for dd = 1:numel(distLocs)
        dLoc = distLocs(dd); 
        count = distRep(dd); % how many times the distractor appears at this location

        idx = mod((0:count-1)' + startOffset, nLocs) + 1; % creates an index from 0 to number of locations looping around 

        dLocs(row:row+count-1) = dLoc; % same distractor location for each loop through
        tLocs(row:row+count-1) = targetLocs(idx); % spreads this distractor across targets

        row = row + count; % start at next row that is not filled

        startOffset = mod(startOffset + 1, nLocs); % rotate start of target
    end % end of dd

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        tLocs,... % target location
        dLocs]; % dist location

end % end of ii

%% Neutral - No distractor 
% attn = 0
% dist = 0
% 48 trials: 24 left; 24 right
% 6 per location

attnCond = 0;
distCond = 0;
distLoc = 0;
targRep = 6;

% create matrix in p.conditions
for ii = 1:num_Cue
    % Determine locations based on cue side
    if ii == 1 % cue right
        targetLocs = right_locs;
    else % cue left
        targetLocs = left_locs;
    end

    nLocs = numel(targetLocs);
    n_trials = targRep*nLocs;

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        repelem(targetLocs(:),targRep),... % target location
        repmat(distLoc,n_trials,1)]; % dist location
end % end of ii

%% Neutral - Distractor Inside 
% attn = 0
% dist = 1 (inside)
% 24 trials: 12 left; 12 right
% target - 3 per location (per side)
% dist - 1 & 9

attnCond = 0;
distCond = 1;
targRep = 3;
lowRep = 1;

% Determine target location based on cue side
for ii = 1:num_Cue
    if ii == 1 % cue right
        targetLocs = right_locs(:);
        highLoc = p.right_high;
    else % cue left
        targetLocs = left_locs(:);
        highLoc = p.left_high;
    end
lowLocs = setdiff(targetLocs, highLoc);
n_trials = targRep*numel(targetLocs);

  tLocs = NaN(n_trials,1);
    dLocs = NaN(n_trials,1);

    row = 1;

    for kk = 1:numel(lowLocs)
        tLocs(row:row+targRep-1) = lowLocs(kk); 
        dLocs(row:row+targRep-1) = highLoc;      
        row = row + targRep;
    end % end of kk

    distOrder = repmat(lowLocs, lowRep, 1);          
    tLocs(row:row+numel(distOrder)-1) = highLoc;      
    dLocs(row:row+numel(distOrder)-1) = distOrder;
    row = row + numel(distOrder);

    n_trials = targRep*numel(targetLocs);

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        tLocs, dLocs]; % target and distractor location


end % end of ii

%% Neutral - Distractor Outside 
% attn = 0
% dist = 2 (outside)
% 24 trials: 12 left; 12 right
% target - 3 per location (per side)
% dist - 1 & 9

attnCond = 0;
distCond = 2;
targRep = 3;
lowRep = 1;
highRep = 9;

% determine target location based on cue side
for ii = 1:num_Cue
    if ii == 1 % cue right
        targetLocs = right_locs;
        distLocs = left_locs;
        highLoc = p.left_high;
    else % cue left
        targetLocs = left_locs;
        distLocs = right_locs;
        highLoc = p.right_high;
    end
targetLocs = targetLocs(:);
nLocs = numel(targetLocs);
n_trials = targRep*nLocs;

    lowLocs  = setdiff(distLocs, highLoc);
    distLocs = [lowLocs(:); highLoc];
    distRep  = [repmat(lowRep, numel(lowLocs), 1); highRep];

dLocs = NaN(n_trials, 1);
tLocs = NaN(n_trials, 1);

    row = 1;
    startOffset = 0;  % rotates which target gets the first assignment each loop through

    for dd = 1:numel(distLocs)
        dLoc = distLocs(dd); 
        count = distRep(dd); % how many times the distractor appears at this location

        idx = mod((0:count-1)' + startOffset, nLocs) + 1; % creates an index from 0 to number of locations looping around 

        dLocs(row:row+count-1) = dLoc; % same distractor location for each loop through
        tLocs(row:row+count-1) = targetLocs(idx); % spreads this distractor across targets

        row = row + count; % start at next row that is not filled

        startOffset = mod(startOffset + 1, nLocs); % rotate start of target
    end % end of dd

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        tLocs,... % target location
        dLocs]; % dist location

end % end of ii

%% Last Minute & Saving

fprintf('Total trials: %d\n', size(p.conditions,1));

n_trials = size(p.conditions, 1);

% this randomizes the trial conditions
p.rnd_idx = randperm(n_trials);
p.conditions = p.conditions(p.rnd_idx, :);

num_Blocks = [3 4 5 6 7 8]';
block_size = 64;
p.conditions = [p.conditions, repmat(p.right_high, n_trials, 1), repmat(p.left_high,  n_trials, 1),... % HPLs
    repelem(num_Blocks,block_size)]; % block number

save(p.fn_matrix, 'p');


