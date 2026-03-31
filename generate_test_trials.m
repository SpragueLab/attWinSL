% generate_test_trials.m
%
% 384 trials - 6 blocks of 64 trials
% baseline blocks: 1 & 2
% test blocks: 9-12

clc; clear

% p.conditions will be n_trials x # cols
% - col 1: attn cond (1 = valid cue; 2 = neutral cue) 75% / 25%
% - col 2: dist cond (0 = absent; 1 = in window; 2 = out window [for valid trials only])
% - col 3: cue direction
% - col 4: target location
% - col 5: distractor location
% - col 6: NaNs (HPL right)
% - col 7: NaNs (HPL left)
% - col 8: block/run number

%% filename and info

p.root = pwd;

% get subject info
prompt = {'SubjID', 'Random seed', 'Target type (1 = shape, 2 = color)'};

s = round(sum(120*clock));
default_ans = {'999', num2str(s), '1'};

box = inputdlg(prompt, 'Enter Subject Information...', 1, default_ans);
if numel(box) ~= numel(default_ans)
    return
end

p.subjID = char(box{1});
p.rnd_seed = str2double(box{2});
p.targetType = str2double(box{3});   % make numeric

rng('default');
rng(p.rnd_seed);

% picking based on target type (shape v color)
if p.targetType == 1
    dataFolderName = 'attdataSL';
elseif p.targetType == 2
    dataFolderName = 'attdataSL2';
else
    error('Invalid targetType. Use 1 (shape) or 2 (color).');
end

% shape/attdataSL OR shape/attdataSL2
p.dataRoot = fullfile(p.root, dataFolderName);
if ~isfolder(p.dataRoot)
    mkdir(p.dataRoot);
end

% subject folder
p.subFolder = ['sub' p.subjID];
p.subDir    = fullfile(p.dataRoot, p.subFolder);
if ~isfolder(p.subDir)
    mkdir(p.subDir);
end

% filename 
p.date = datestr(now, 30); 

p.fn_matrix = fullfile(p.subDir, sprintf( ...
    'TestTrialMatrix_s%s_t%d_%s.mat', ...
    p.subjID, p.targetType, p.date));


%% set up
p.conditions = [];

num_Cue = 2;

right_locs = [1 2 7 8];
left_locs = [3 4 5 6];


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
% dist - 9 per location (per side)

attnCond = 1;
distCond = 1;
targRep = 9;

% Determine target location based on cue side
for ii = 1:num_Cue
    if ii == 1 % cue right
        targetLocs = right_locs;
    else % cue left
        targetLocs = left_locs;
    end
targetLocs = targetLocs(:);
nLocs = numel(targetLocs);

assert(mod(targRep, nLocs-1)==0); % make sure it is possible to balance evenly
otherRep = targRep/(nLocs-1);   % times each distractor should appear at the other locations when the target appears at one location (we will repeat them later)

tLocs = repelem(targetLocs, targRep); % creating target location column repeated for each location

dLocs = []; 
for tt = targetLocs'
    otherLocs = targetLocs(targetLocs ~= tt); % the 3 other distractor locations (not equal to target)
    dLocs = [dLocs; repelem(otherLocs(:), otherRep)]; % repeat other (not equal to target) distractor locations otherRep times
end % end of tt

n_trials = numel(tLocs);

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        tLocs,... % target location
        dLocs]; % distractor location

end % end of ii

%% Cued - Distractor Outside
% attn = 1
% dist = 2 (outside)
% 72 trials: 36 left; 36 right
% target - 9 per location (per side)
% dist - 9 per location (per side)

attnCond = 1;
distCond = 2;
targRep = 9;

for ii = 1:num_Cue
    if ii == 1 % cue right
        targetLocs = right_locs;
        distLocs = left_locs;
    else % cue left
        targetLocs = left_locs;
        distLocs = right_locs;
    end
targetLocs = targetLocs(:);
distLocs = distLocs(:);

    tLocs = [];
    dLocs = [];
    for ss = 1:targRep
        tLocs = [tLocs; targetLocs]; % each target once per repeat
        dLocs = [dLocs; circshift(distLocs, ss-1)]; % shift changes the pairing each repeat
    end
    
    n_trials = numel(tLocs);

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        tLocs,... % target location
        dLocs]; % distractor location

end % end of ii

%% Neutral - No distractor
% attn = 2
% dist = 0
% 48 trials: 24 left; 24 right
% target - 6 per location (per side)

attnCond = 2;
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
% attn = 2
% dist = 1 (inside)
% 24 trials: 12 left; 12 right
% target - 3 per location (per side)
% dist - 3 per location (per side)

attnCond = 2;
distCond = 1;
targRep = 3;

% Determine target location based on cue side
for ii = 1:num_Cue
    if ii == 1 % cue right
        targetLocs = right_locs;
    else % cue left
        targetLocs = left_locs;
    end

targetLocs = targetLocs(:);
for rr = 1:targRep
n_trials = numel(targetLocs);

tLocs = targetLocs(randperm(numel(targetLocs)));
dLocs = targetLocs(randperm(numel(targetLocs)));
    while any(dLocs == tLocs)
        dLocs = targetLocs(randperm(numel(targetLocs)));
    end

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        tLocs,... % target location
        dLocs]; % distractor location
end % end of rr
end % end of ii

%% Neutral - Distractor Outside
% attn = 2
% dist = 2 (outside)
% 24 trials: 12 left; 12 right
% target - 3 per location (per side)
% dist - 3 per location (per side)

attnCond = 2;
distCond = 2;
targRep = 3;

for ii = 1:num_Cue
    if ii == 1 % cue right
        targetLocs = right_locs;
        distLocs = left_locs;
    else % cue left
        targetLocs = left_locs;
        distLocs = right_locs;
    end

targetLocs = targetLocs(:);
distLocs   = distLocs(:);
for rr = 1:targRep
n_trials = numel(targetLocs);
tLocs = targetLocs(randperm(numel(targetLocs)));
dLocs = distLocs(randperm(numel(distLocs)));

    p.conditions = [p.conditions; repmat(attnCond,n_trials,1), repmat(distCond,n_trials,1),... % conditions
        repmat(ii,n_trials,1),... % cue side
        tLocs,... % target location
        dLocs]; % distractor location
end % end of rr
end % end of ii


%% Last Minute & Saving

fprintf('Total trials: %d\n', size(p.conditions,1));

n_trials = size(p.conditions, 1);

% randomize all trials first
p.rnd_idx = randperm(n_trials);
p.conditions = p.conditions(p.rnd_idx, :);

% split into baseline and test by subcondition
% baseline = blocks 1 & 2 (128 trials = 1/3)
% test = blocks 9-12 (256 trials = 2/3)
baseline_size = 128;
test_size = 256;
block_size = 64;

% get unique subconditions (col 1 = attn, col 2 = dist)
subconds = unique(p.conditions(:,1:2), 'rows');

baseline_idx = [];
test_idx = [];

for sc = 1:size(subconds,1)
    % find all trials in this subcondition
    match = find(p.conditions(:,1) == subconds(sc,1) & ...
                 p.conditions(:,2) == subconds(sc,2));
    
    % randomly shuffle within subcondition
    match = match(randperm(numel(match)));
    
    % split 1/3 to baseline, 2/3 to test
    n_base = round(numel(match) / 3);
    baseline_idx = [baseline_idx; match(1:n_base)];
    test_idx     = [test_idx;     match(n_base+1:end)];
end

% shuffle within each phase
baseline_idx = baseline_idx(randperm(numel(baseline_idx)));
test_idx     = test_idx(randperm(numel(test_idx)));

% assign block numbers
block_nums = nan(n_trials, 1);
baseline_blocks = [1 2];
test_blocks     = [9 10 11 12];

for bb = 1:numel(baseline_blocks)
    rows = baseline_idx((bb-1)*block_size+1 : bb*block_size);
    block_nums(rows) = baseline_blocks(bb);
end

for bb = 1:numel(test_blocks)
    rows = test_idx((bb-1)*block_size+1 : bb*block_size);
    block_nums(rows) = test_blocks(bb);
end

% reorder trials so block numbers are sequential
[~, sort_idx] = sort(block_nums);
p.conditions = p.conditions(sort_idx, :);
block_nums = block_nums(sort_idx);

p.conditions = [p.conditions, repmat(p.right_high, n_trials, 1), repmat(p.left_high, n_trials, 1), block_nums];

save(p.fn_matrix, 'p');








