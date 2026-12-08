# Downloads the speech model (needs internet once). Usage: .\download_ai_models.ps1 -Model small
param([ValidateSet("tiny","base","small","medium")][string]$Model = "small")
. "$PSScriptRoot\_common.ps1"
Push-Location $Root
& $Python -c "from faster_whisper import WhisperModel; WhisperModel('$Model', device='cpu', compute_type='int8', download_root='models'); print('model ready: $Model')"
Pop-Location
