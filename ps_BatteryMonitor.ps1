# custom properties of Get-Battery 
$bat_properties = @('EstimatedChargeRemaining', 'EstimatedRunTime', 'BatteryStatus', 'DesignVoltage')
# custom properties of Get-BatteryStatus
$batstatus_properties = @('ChargeRate', 'DischargeRate', 'RemainingCapacity', 'Voltage')
function Get-BatteryStatus { Get-CimInstance -Namespace root\wmi -ClassName batterystatus }
function Get-Battery { Get-WmiObject win32_battery }
function Get-BatteryStat { Get-WmiObject -Class BatteryStaticData -Namespace ROOT\WMI }
function Get-FullChargedCapacity { (Get-WmiObject -Class BatteryFullChargedCapacity -Namespace ROOT\WMI).FullChargedCapacity }

function Avg {
	param ($old, $new, $num)
	$old + ($new - $old)/$num
}

# $BatStatistic custom function - refreshing battery data
$Update = {
    $batstatus = Get-BatteryStatus
    $battery = Get-Battery
    # filling $bat_properties from $battery
    $bat_properties | ForEach-Object{$this.$_ = $battery.$_}
    # filling  $batstatus_properties from $batstatus
    $batstatus_properties | ForEach-Object{$this.$_ = $batstatus.$_}
    # charging, charge rate is not equal 0
    if ($this.ChargeRate -ne 0) {
        # charging starts
        # data has not yet been accumulated, so reset statistics of previous charging.
        if ($this.ChargeAvg -eq 0) {
            $this.ChargeAvg = $this.ChargeRate
            $this.ChargeMax=$this.ChargeRate
            $this.ChargeMin=$this.ChargeRate
        # update statistics
        } else {
            $this.ChargeUpdatedCount += 1
            $this.ChargeAvg = Avg $this.ChargeAvg $this.ChargeRate $this.ChargeUpdatedCount
            if ($this.ChargeRate -gt $this.ChargeMax ) {$this.ChargeMax=$this.ChargeRate}
            if ($this.ChargeRate -lt $this.ChargeMin ) {$this.ChargeMin=$this.ChargeRate}
        }
    }
    # discharghing, discharge rate not equal 0
    if ($this.DischargeRate -ne 0) {
        # discharghing starts
        # data has not yet been accumulated, so reset statistics of previous discharging.
        if ($this.DischargeAvg -eq 0) {
            $this.DischargeAvg = $this.DischargeRate
            $this.DischargeMax=$this.DischargeRate
            $this.DischargeMin=$this.DischargeRate
        # update statistics
        } else {
            $this.DischargeUpdatedCount += 1
            $this.DischargeAvg = Avg $this.DischargeAvg $this.DischargeRate $this.DischargeUpdatedCount
            if ($this.DischargeRate -gt $this.DischargeMax ) {$this.DischargeMax=$this.DischargeRate}
            if ($this.DischargeRate -lt $this.DischargeMin ) {$this.DischargeMin=$this.DischargeRate}
        }
    }
}

# $BatStatistic custom fucntion - reset statistics
$Reset = {
    $this.ChargeMin = $this.ChargeRate
    $this.ChargeMax = $this.ChargeRate
    $this.ChargeAvg = $this.ChargeRate
    $this.ChargeUpdatedCount = 1
    $this.DischargeMin = $this.DischargeRate
    $this.DischargeMax = $this.DischargeRate
    $this.DischargeAvg = $this.DischargeRate
    $this.DischargeUpdatedCount = 1
}

# new obj $BatStatistic
function Get-BatInfo {
    $batstatus = Get-BatteryStatus
    $battery = Get-Battery

    $BatStatistic = [PSCustomObject]@{
        ChargeMin = $batstatus.ChargeRate
        ChargeMax = $batstatus.ChargeRate
        ChargeAvg = $batstatus.ChargeRate
        ChargeUpdatedCount = 1
        DischargeMin = $batstatus.DischargeRate
        DischargeMax = $batstatus.DischargeRate
        DischargeAvg = $batstatus.DischargeRate
        DischargeUpdatedCount = 1
    }
    $bat_properties | ForEach-Object{$BatStatistic | Add-Member -MemberType NoteProperty -Name $_ -Value $battery.$_}
    $batstatus_properties | ForEach-Object{$BatStatistic | Add-Member -MemberType NoteProperty -Name $_ -Value $batstatus.$_}
    $memberParam = @{
        MemberType = "ScriptMethod"
        InputObject = $BatStatistic
        Name = "Update"
        Value = $Update
    }
    Add-Member @memberParam
    $memberParam = @{
        MemberType = "ScriptMethod"
        InputObject = $BatStatistic
        Name = "Reset"
        Value = $Reset
    }
    Add-Member @memberParam
    return $BatStatistic
}

# output to text file
function Report-File {
	param ( $text )
	$text | Out-File $file_report -Append -Encoding utf8
}

# output to console and file
function Report {
    param ($text)
    #$text = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + " $($BatStat.EstimatedChargeRemaining)% $text"
    $text = "{0} {1,4} {2,5:n2}Wh {3}" -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'), "$($BatStat.EstimatedChargeRemaining)%", ($BatStat.RemainingCapacity/1000), "$text"
    Write-Host $text
    Report-File $text
}

# discharging statistics string to output
function Report-Discharging {
   if ($BatStat.DischargeAvg -gt 0) {
        $text = '{0:n2} W (min: {1:n2}, max: {2:n2})' -f ($BatStat.DischargeAvg/1000), ($BatStat.DischargeMin/1000), ($BatStat.DischargeMax/1000)
        $text = "$($stop_watch.Elapsed.ToString('dd\.hh\:mm\:ss')) $text"
        return $text
   }
}

# charging statistics string to output
function Report-Charging {
    if ($BatStat.ChargeAvg -gt 0) {
        $text = '{0:n2} W (min: {1:n2}, max: {2:n2})' -f ($BatStat.ChargeAvg/1000), ($BatStat.ChargeMin/1000), ($BatStat.ChargeMax/1000)
        $text = "$($stop_watch.Elapsed.ToString('dd\.hh\:mm\:ss')) $text"
        return $text
    }
}

# text file
$file_report = "$($MyInvocation.MyCommand.Path)_report.txt"
$BatStat = Get-BatInfo
# timer
$stop_watch = [system.diagnostics.stopwatch]::startNew()
Write-Host ("`n"*10)
# previous battery property values for comparison
$conditions_to_report = @{
    BatteryStatus=$BatStat.BatteryStatus
    ChargeRate=$BatStat.ChargeRate
    DischargeRate=$BatStat.DischargeRate
    RemainingCapacity=$BatStat.RemainingCapacity
}
Write-Host (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') "Ctrl-R - report and clear, Ctrl-N - clear counters"
$bat_info = Get-BatteryStat | Select-Object UniqueID, DesignedCapacity 
$bat_info | Add-Member -Type NoteProperty -Name FullChargedCapacity -Value (Get-FullChargedCapacity)
Report $bat_info -join ''
while ($true) {
    $BatStat.Update()
    $should_reset = $false
    # Charging stopped
    if ($conditions_to_report.ChargeRate -gt 0 -and $BatStat.ChargeRate -eq 0) {
        Report "Charging stopped $(Report-Charging)"
        $should_reset = $true
        $conditions_to_report.ChargeRate = $BatStat.ChargeRate
    }
    # Charging started
    if ($conditions_to_report.ChargeRate -eq 0 -and $BatStat.ChargeRate -gt 0) {
        Report 'Charging started'
        $stop_watch.Start() 
        $conditions_to_report.ChargeRate = $BatStat.ChargeRate
    }
    # Discharging stopped
    if ($conditions_to_report.DischargeRate -gt 0 -and $BatStat.DischargeRate -eq 0) {
        Report "Discharging stopped $(Report-Discharging)"
        $should_reset = $true
        $conditions_to_report.DischargeRate = $BatStat.DischargeRate
    }
    # Discharging started
    if ($conditions_to_report.DischargeRate -eq 0 -and $BatStat.DischargeRate -gt 0) {
        $stop_watch.Start() 
        Report 'Discharging started'
        $conditions_to_report.DischargeRate = $BatStat.DischargeRate
    }
    # AC power changed
    if ($conditions_to_report.BatteryStatus -ne $BatStat.BatteryStatus) {
        if ($BatStat.BatteryStatus -eq 2) {Report 'AC Power'}
        $conditions_to_report.BatteryStatus = $BatStat.BatteryStatus
    }
    # Remaining capacity changed, but no charging, no discharing
    if ($conditions_to_report.RemainingCapacity -ne $BatStat.RemainingCapacity) {
        if ($BatStat.ChargeRate -eq 0 -and $BatStat.DischargeRate -eq 0) {Report 'RemainingCapacity changed'}
        $conditions_to_report.RemainingCapacity = $BatStat.RemainingCapacity
    }
    if ($should_reset) {
        $BatStat.Reset()
        $stop_watch.Restart()
    }
    if ($stop_watch.IsRunning -and $BatStat.ChargeRate -eq 0 -and $BatStat.DischargeRate -eq 0) {$stop_watch.Stop()}

    if ($BatStat.BatteryStatus -eq 2) {
    # AC Power
        $status = "{0}% {1} Wh" -f $BatStat.EstimatedChargeRemaining, ($BatStat.RemainingCapacity/1000)
        Write-Progress -Activity "EstimatedChargeRemaining" -PercentComplete $BatStat.EstimatedChargeRemaining -Status $status
    	$status = '{0:n2} W (min: {1:n2}, max: {2:n2}, avg: {3:n2})' -f ($BatStat.ChargeRate/1000), ($BatStat.ChargeMin/1000), ($BatStat.ChargeMax/1000), ($BatStat.ChargeAvg/1000)
        $status += " Elapsed: $($stop_watch.Elapsed.ToString('dd\.hh\:mm\:ss'))"
        if ($BatStat.ChargeRate) {
            $charge_percent = $BatStat.ChargeRate/$BatStat.ChargeMax*100
            $activity = 'AC Power. Charging'
        } else {
            $activity = 'AC Power'
            $charge_percent = 0
        }
        Write-Progress -id 1 -Activity $activity -PercentComplete $charge_percent -Status $status
    } else {
    # Discharging
        $status = "{0}% {1} Wh {2:n2} hours" -f $BatStat.EstimatedChargeRemaining, ($BatStat.RemainingCapacity/1000), ($BatStat.EstimatedRunTime/60)
        Write-Progress -Activity "EstimatedChargeRemaining" -PercentComplete $BatStat.EstimatedChargeRemaining -Status $status
        if ($BatStat.DischargeRate) {$discharge_percent = $BatStat.DischargeRate/$BatStat.DischargeMax*100} else {$discharge_percent = 0}
        $status = '{0:n2} W (min: {1:n2}, max: {2:n2}, avg: {3:n2})' -f ($BatStat.DischargeRate/1000), ($BatStat.DischargeMin/1000), ($BatStat.DischargeMax/1000), ($BatStat.DischargeAvg/1000)
        $status += " Elapsed: $($stop_watch.Elapsed.ToString('dd\.hh\:mm\:ss'))"
        Write-Progress -id 1 -Activity "Discharging" -PercentComplete $discharge_percent -Status $status
    } 

    if ([Console]::KeyAvailable) {
        $key = [Console]::ReadKey($true)
        if ($key.key -eq "R" -and $key.modifiers -eq "Control") {
            $text=Report-Charging
            if ($text) {Report "Charging stat: $text"}
            $text=Report-Discharging
            if ($text) {Report "Discharging stat: $text"}
            $BatStat.Reset()
            $stop_watch.Restart() 
        } elseif ($key.key -eq "N" -and $key.modifiers -eq "Control") {
            $BatStat.Reset()
            $stop_watch.Restart() 
        }
      }
	start-sleep 1
}
