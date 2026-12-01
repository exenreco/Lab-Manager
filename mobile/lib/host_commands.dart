// Fixed read-only collectors shared with src/monitoring_probe.rs.

const linuxCollector = r"""LC_ALL=C; export LC_ALL
awk '/^cpu /{idle=$5+$6; total=0; for(i=2;i<=9;i++)total+=$i; print total,idle}' /proc/stat
sleep 1
awk '/^cpu /{idle=$5+$6; total=0; for(i=2;i<=9;i++)total+=$i; print total,idle}' /proc/stat
awk '/MemTotal:/{t=$2}/MemAvailable:/{a=$2}END{if(t>0)printf "memory=%.2f\n",100*(t-a)/t}' /proc/meminfo
df -P / | awk 'NR==2{gsub(/%/,"",$5);print "disk=" $5}'
awk '{print "uptime=" $1}' /proc/uptime
awk -F '[: ]+' 'NR>2 && $2!="lo"{r+=$3;s+=$11}END{print "received=" r;print "sent=" s}' /proc/net/dev
""";

const unifiCollector = r"""LC_ALL=C; export LC_ALL
awk '/^cpu /{idle=$5+$6; total=0; for(i=2;i<=9;i++)total+=$i; print total,idle}' /proc/stat
sleep 1
awk '/^cpu /{idle=$5+$6; total=0; for(i=2;i<=9;i++)total+=$i; print total,idle}' /proc/stat
awk '/^MemTotal:/{t=$2}/^MemAvailable:/{a=$2;found=1}/^MemFree:/{f=$2}/^Buffers:/{b=$2}/^Cached:/{c=$2}/^SReclaimable:/{r=$2}/^Shmem:/{s=$2}END{if(t>0){if(!found)a=f+b+c+r-s;if(a<0)a=0;if(a>t)a=t;printf "memory=%.2f\n",100*(t-a)/t}}' /proc/meminfo
df -P / 2>/dev/null | awk 'NR==2{for(i=1;i<=NF;i++)if($i ~ /^[0-9]+%$/){gsub(/%/,"",$i);print "disk=" $i;break}}'
awk '{print "uptime=" $1}' /proc/uptime
awk -F '[: ]+' 'NR>2 && $2!="lo"{r+=$3;s+=$11}END{print "received=" r;print "sent=" s}' /proc/net/dev
""";

const macCollector = r"""LC_ALL=C; export LC_ALL
top -l 2 -n 0 -s 1 | awk '/CPU usage:/{v=$7}END{gsub(/%/,"",v);print "cpu=" 100-v}'
vm_stat | awk '/page size of/{p=$8}/Pages free:/{f=$3}/Pages inactive:/{i=$3}/Pages speculative:/{s=$3}END{gsub(/\./,"",f);gsub(/\./,"",i);gsub(/\./,"",s);printf "available=%.0f\n",(f+i+s)*p}'
sysctl -n hw.memsize | awk '{print "total=" $1}'
df -P / | awk 'NR==2{gsub(/%/,"",$5);print "disk=" $5}'
sysctl -n kern.boottime | awk -v n="$(date +%s)" '{gsub(/,/,"",$4);print "uptime=" n-$4}'
netstat -ibn | awk '$3 ~ /^<Link/ && $1 !~ /^lo/{r+=$7;s+=$10}END{print "received=" r;print "sent=" s}'
""";

const windowsCollector =
    r"""$ErrorActionPreference='Stop';$c=[Globalization.CultureInfo]::InvariantCulture;[Threading.Thread]::CurrentThread.CurrentCulture=$c;$o=Get-CimInstance Win32_OperatingSystem;$p=Get-CimInstance Win32_Processor;$d=Get-CimInstance Win32_LogicalDisk -Filter ('DeviceID='''+$env:SystemDrive+'''');'cpu='+[string](($p|Measure-Object LoadPercentage -Average).Average);'memory='+[string](100*(1-$o.FreePhysicalMemory/$o.TotalVisibleMemorySize));'disk='+[string](100*(1-$d.FreeSpace/$d.Size));'uptime='+[string]([datetime]::Now-$o.LastBootUpTime).TotalSeconds;$n=Get-NetAdapterStatistics;'received='+[string](($n|Measure-Object ReceivedBytes -Sum).Sum);'sent='+[string](($n|Measure-Object SentBytes -Sum).Sum)""";
