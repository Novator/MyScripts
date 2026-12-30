#!/usr/bin/env ruby
# encoding: UTF-8
# coding: UTF-8

# Utility for disconnecting inet link after limit. Example:
# ruby ./inet-off.rb ppp0 99 33
# means the connection ppp0 will break after achieving 99 Mb, 33 Mb was spent before.
# 2026 (c) GNU GPLv2. Michael Galyuk (robux@mail.ru)

require "open3"

def show_mes(mes)
  puts Time.now.strftime('%H:%M:%S')+' '+mes
end

inet = nil
limit = 99
spent = 0

inet = ARGV[0].strip if ARGV[0]
if ARGV[1]
  limit = ARGV[1].strip
  limit = limit.to_f
end
if ARGV[2]
  spent = ARGV[2].strip
  spent = spent.to_f
end

if inet
  show_mes('Controlling interface: '+inet+'  to Limit: '+limit.to_s+'Mb,  Spent='+spent.to_s)
else
  puts "Set interface!\nFor example: inet-off.rb ppp0 [limit] [spent]"
  exit 1
end

prev_sum = nil
processed = true

while processed

  #stdout, stderr, status = Open3.capture3("git", "status", "--porcelain")
  stdout, stderr, status = Open3.capture3('ifconfig '+inet)
  #raise stderr unless status.success?

  if status.success?
    #p [stdout, stderr, status]

    rx_num = 0
    tx_num = 0

    #files = stdout.lines.map { |line| line[3..]&.strip }.compact
    stdout.lines.map do |line|
      #p line
      st = line[9,5]
      if st=='X pac'
        ind = line.index('bytes')+6
        num = line[ind..-1]
        #p num
        ind = num.index(' ')+1
        #p ind
        num = num[0, ind-1]
        #puts 'num['+line[8]+']='+num
        if line[8]=='R'
          rx_num = num.to_i
        else
          tx_num = num.to_i
          break if rx_num>0
        end
      end
    end

    sum = rx_num + tx_num
    sum = sum.fdiv(1024*1024)
    if prev_sum and (sum<prev_sum)
      spent += prev_sum
      show_mes('New spent='+spent.round(2).to_s+' by adding '+prev_sum.round(2).to_s+' after reconnection!')
    end
    prev_sum = sum
    sum += spent
    tail = limit-sum
    part = sum.fdiv(limit)*100.0
    show_mes('traff='+sum.round(2).to_s+' ('+ part.round(1).to_s+'% of '+limit.to_s+') tail='+tail.round(1).to_s)

    if sum>=limit
      processed = false
      #comm='ip link change '+inet+' down'
      #comm='kill "$(cat /run/ppp0.pid)"'
      #comm='poff'
      #comm='ppp-off'
      #comm='killall pppd'
      comm='nmcli device disconnect '+inet
      stdout, stderr, status = Open3.capture3(comm)
      comm += ' (exit='+status.exitstatus.to_s+')'
      #raise stderr unless status.success?
      #if status.exitstatus==0
      if status.success?
        show_mes('OK: '+comm)
      else
        show_mes('NMcli error: '+stderr.inspect+' ['+comm+']')
      end
      if inet[0, 3]=='ppp'
        comm='poff'
        stdout, stderr, status = Open3.capture3(comm)
        comm += ' (exit='+status.exitstatus.to_s+')'
        #raise stderr unless status.success?
        if status.success?
          show_mes('OK: '+comm)
        else
          show_mes('Poff error: '+stderr.inspect+' ['+comm+']')
        end
      end
    elsif tail<2
      sleep 0.5
    elsif tail<10
      sleep 1
    elsif tail<20
      sleep 3
    else
      sleep 10
    end
  else
    show_mes('IFconfig error: '+stderr.inspect)
    sleep 7
  end
end

#Open3.popen2("journalctl -f") do |_stdin, stdout, _wait_thr|
#  stdout.each_line do |line|
#    puts Regexp.last_match(1) if line =~ /error:\s*(.+)/i
#  end
#end

