# сбор статистики работы аккумулятора ноутбука в файл CSV

$fields_to_report='EstimatedChargeRemaining', 'EstimatedRunTime', 'RemainingCapacity'

Import-Module -Name $PSScriptRoot\ps_BatteryStat\ps_BatteryStat

$file_report = "$($MyInvocation.MyCommand.Path)_report.csv"
$time_interval = 1  # minutes
$csv_delimiter = ';'

function Out-File-CSV {
    # дополнительный объект с полями csv
    $report_data = [PSCustomObject]@{
                    DateTime=(Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
                }
    $fields_to_report | ForEach-Object {$report_data | Add-Member -MemberType NoteProperty -Name $_ -Value $BatStat.$_}
    $report_data | Add-Member -MemberType NoteProperty -Name ChargeRate -Value $BatStat.ChargeRate
    $report_data | Add-Member -MemberType NoteProperty -Name ChargeRate_Avg -Value ([math]::Round($BatStat.ChargeStat.avg))
    $report_data | Add-Member -MemberType NoteProperty -Name ChargeRate_Min -Value $BatStat.ChargeStat.min
    $report_data | Add-Member -MemberType NoteProperty -Name ChargeRate_Max -Value $BatStat.ChargeStat.max
    $report_data | Add-Member -MemberType NoteProperty -Name DischargeRate -Value $BatStat.DischargeRate
    $report_data | Add-Member -MemberType NoteProperty -Name DischargeRate_Avg -Value ([math]::Round($BatStat.DischargeStat.avg))
    $report_data | Add-Member -MemberType NoteProperty -Name DischargeRate_Min -Value $BatStat.DischargeStat.min
    $report_data | Add-Member -MemberType NoteProperty -Name DischargeRate_Max -Value $BatStat.DischargeStat.max
    
    $report_data | Export-Csv $file_report -Append -NoTypeInformation -Delimiter $csv_delimiter
    
}

function Out-Console {
    # вывод информации на консоль, для удобства перевожу ед.измерений
    # miliwatts -> watts, округляю до двух знаков
    # minutes -> 00:00:00 (HH:mm:ss)
    # EstimatedRunTime - вычисляю по среднему DischargeRate_Avg

    # вывожу информаци, если есть активность с батареей(заряд, разряд)
    if ($BatStat.DischargeStat.avg -gt 0 -or $BatStat.ChargeStat.Avg -gt 0 -or $conditions_to_report.RemainingCapacity -ne $BatStat.RemainingCapacity) {
        $report_data = [PSCustomObject]@{
            DateTime=(Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
            EstimatedChargeRemaining = $BatStat.EstimatedChargeRemaining # percents
            RemainingCapacity = $BatStat.RemainingCapacity/1000 # Wh
            ChargeRate_Avg = $BatStat.ChargeStat.Avg/1000 # watts
            DischargeRate_Avg = $BatStat.DischargeStat.Avg/1000 # watts
            EstimatedRunTime = New-TimeSpan -Minutes 0
            EstimatedRunTime_2 = New-TimeSpan -Minutes $BatStat.EstimatedRunTime
        }
        if ($BatStat.BatteryStatus -eq 1) {
            $report_data.EstimatedRunTime = New-TimeSpan -Minutes ([math]::Round($report_data.RemainingCapacity*60/$report_data.DischargeRate_Avg))
        }
        # $report_data.psobject.Properties.value -join' ' 
        # $text = "{0} {1,4}% {2}Wh {3:n2} {4:n2} {5}" -f $report_data.DateTime, `
            # $report_data.EstimatedChargeRemaining, $report_data.ChargeRate_Avg, $report_data.DischargeRate_Avg, $report_data.EstimatedRunTime
        $text = "{0} {1,3}% {2,5:n2}Wh {3,5:n2}W {4,5:n2}W {5}" -f $report_data.DateTime, `
            $report_data.EstimatedChargeRemaining, $report_data.RemainingCapacity, `
            $report_data.ChargeRate_Avg, $report_data.DischargeRate_Avg, $report_data.EstimatedRunTime
        Write-Host $text
       $conditions_to_report.RemainingCapacity=$BatStat.RemainingCapacity
    }
}

$stop_watch = [system.diagnostics.stopwatch]::startNew()
$BatStat = Get-BatInfo
Write-Host "Report file: $file_report"
Write-Host "Time inverval: $time_interval min"
$conditions_to_report = @{
    BatteryStatus=$BatStat.BatteryStatus
    ChargeRate=$BatStat.ChargeRate
    DischargeRate=$BatStat.DischargeRate
    RemainingCapacity=$BatStat.RemainingCapacity
}
while ($true) {
    $BatStat.Update()
    start-sleep 1
    # каждый интервал $time_interval вывожу информацию в файл и на консоль.
    # и обнуляю накопленную статистику
    if ($stop_watch.Elapsed.TotalMinutes -ge $time_interval) {
        Out-File-CSV
        Out-Console
        $BatStat.Reset()
        $stop_watch.Restart()
    }
}