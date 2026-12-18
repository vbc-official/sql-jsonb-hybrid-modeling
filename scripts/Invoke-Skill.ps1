<#
.SYNOPSIS
PowerShell runner for standalone skill repository sql-jsonb-hybrid-modeling.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/sql-jsonb-hybrid-modeling'
)

$ErrorActionPreference = 'Stop'
$SkillId = '074'
$SkillSlug = 'sql-jsonb-hybrid-modeling'
$RepoUrl = 'https://github.com/vbc-official/sql-jsonb-hybrid-modeling.git'

$RequiredInputs = @(
    @{ Field = 'Attribute Stability'; Detail = 'Which fields are universal/queried vs sparse/tenant-specific.' },
    @{ Field = 'Query & Update Patterns'; Detail = 'Containment (@>), key extraction (->>), or frequent partial key updates.' },
    @{ Field = 'Payload Size'; Detail = 'Average and max JSONB document size (TOAST threshold is ~2 KB).' },
    @{ Field = 'PostgreSQL Version'; Detail = 'PG 12+ (SQL/JSON path), PG 14+ (subscripting), or PG 17+ (JSON_TABLE).' }
)
$Checklist = @(
    'Hybrid relational + JSONB table DDL with promoted core columns.',
    'CHECK constraint (or pg_jsonschema) validating JSONB shape.',
    'Matched index strategy (GIN jsonb_path_ops for @> or expression B-tree for ->>).',
    'EXPLAIN (ANALYZE) proof confirming index usage on JSONB predicates.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'When and How to Model Semi-Structured JSONB Columns Safely'
            Category = 'Database & SQL Engineering'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
