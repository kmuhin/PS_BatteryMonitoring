# Get-BatInfo -> pscustomobject:
# Info = @{UniqueID, DesignedCapacity, FullChargedCapacity}
# EstimatedChargeRemaining (percent)
# EstimatedRunTime (minutes)
# BatteryStatus (1 - Battery Power, 2 - AC Power)
# DesignVoltage (millivolts)
# ChargeRate (milliwatts)
# DischargeRate (milliwatts)
# RemainingCapacity (mWh)
# Voltage (millivolts)
# ChargeStat = @{avg, min, max, count}
# DischargeStat = @{avg, min, max, count}

$bat_properties = @('EstimatedChargeRemaining', 'EstimatedRunTime', 'BatteryStatus', 'DesignVoltage')
$batstatus_properties = @('ChargeRate', 'DischargeRate', 'RemainingCapacity', 'Voltage')

Function Get-BatteryStatus { Get-CimInstance -Namespace root\wmi -ClassName batterystatus }
Function Get-Battery { Get-WmiObject win32_battery }
Function Get-BatteryStat { Get-WmiObject -Class BatteryStaticData -Namespace ROOT\WMI }
Function Get-FullChargedCapacity { (Get-WmiObject -Class BatteryFullChargedCapacity -Namespace ROOT\WMI).FullChargedCapacity }

Function Measure-Avg {
	param ($old, $new, $num)
	$old + ($new - $old)/$num
}
Function Update-Stat {
    param($data, $value)
    if ($value -eq 0) {return}
    if ($data.count -eq 0){
        $data.avg = $value
        $data.min = $value
        $data.max = $value
        $data.count = 1
    } else {
        $data.count += 1
        $data.avg = Measure-Avg -old $data.avg -new $value -num $data.count
        if ($value -lt $data.min) {$data.min=$value}
        if ($value -gt $data.max) {$data.max=$value}
    }
}
$Update = {
    $batstatus = Get-BatteryStatus
    $battery = Get-Battery
    $bat_properties | ForEach-Object{$this.$_ = $battery.$_}
    $batstatus_properties | ForEach-Object{$this.$_ = $batstatus.$_}
    Update-Stat $this.ChargeStat $batstatus.ChargeRate
    Update-Stat $this.DischargeStat  $batstatus.DischargeRate
}

$Reset = {
    $batstatus = Get-BatteryStatus
    $battery = Get-Battery
    $bat_properties | ForEach-Object{$this.$_ = $battery.$_}
    $batstatus_properties | ForEach-Object{$this.$_ = $batstatus.$_}
    $this.ChargeStat = @{avg=$batstatus.ChargeRate; min=$batstatus.ChargeRate; max=$batstatus.ChargeRate; count=0}
    $this.DischargeStat =@{avg=$batstatus.DischargeRate; min=$batstatus.DischargeRate; max=$batstatus.DischargeRate; count=0}
}
Function Get-BatInfo {
    $batstatus = Get-BatteryStatus
    $battery = Get-Battery
    $batstat = Get-BatteryStat
    $bat_info = Get-BatteryStat | Select-Object UniqueID, DesignedCapacity 
	$bat_info | Add-Member -Type NoteProperty -Name FullChargedCapacity -Value (Get-FullChargedCapacity)
    $BatStatistic = [PSCustomObject]@{
    	Info = $bat_info
    	DesignedCapacity = $batstat.DesignedCapacity
    	FullChargedCapacity = Get-FullChargedCapacity
        ChargeStat = @{avg=$batstatus.ChargeRate; min=$batstatus.ChargeRate; max=$batstatus.ChargeRate; count=0}
        DischargeStat =@{avg=$batstatus.DischargeRate; min=$batstatus.DischargeRate; max=$batstatus.DischargeRate; count=0}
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

