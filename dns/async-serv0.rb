#!/usr/bin/env ruby
# encoding: UTF-8
# coding: UTF-8

# Local DNS server for smart routing of queries
# RU: Локальный DNS-сервер для умной диспетчеризации запросов
#
# This program is free software and distributed under the GNU GPLv2
# RU: Это свободное программное обеспечение распространяется под GNU GPLv2
# 2026 (c) Michael Galyuk
# RU: 2026 (c) Михаил Галюк

#TODO:
#1) сохранение доменов и IP в локальном кеше (txt-файл): "google.com 10.11.12.13  2026.09.15 23:58"
#2) при наличии свежей записи брать из кеша
#3) при повторных запросах за малый интервал обновлять кеш

require 'uri'
require 'async/dns'


INTERNAL_LIST = [
't2.ru',
'mail.ru',
'ya.ru',
'vk.com',
'yandex.ru',
'yandex.net',
'ozon.ru',
'ozonusercontent.com',
'opennet.ru',
'gismeteo.ru',
'habr.com',
'linux.org.ru',
'yoomoney.ru',
'nalog.ru',
'sberbank.ru',
'gosuslugi.ru',
'ngenix.net'
]

EXTERNAL_LIST = [
'google.com',
'googlevideo.com',
'youtube.com',
'instagram.com',
'cdninstagram.com',
'facebook.com',
'fbcdn.net',
'ytimg.com',
'bestchange.net',
'bestchange.ru',
'wikipedia.org'
]

def domain_in_list?(name, list)
  list.include?(name)
end

def get_base_domain(url, simple=nil, del_www=true)
  res = nil
  if url
    url.strip!
    #p '^^^^^'
    #p url
    begin
      #url = "http://#{url}" if URI.parse(url).scheme.nil?
      url = '//'+url if not url.include?('//')
      res = URI.parse(url).host
      #p res
      res.downcase! if res
    rescue URI::InvalidURIError
      res = nil
    end
    if res
      res = res[4..-1] if del_www and res.start_with?('www.')
      res = res.split('.').last(2).join('.') if res and simple
    end
  end
  res
end

def get_doman_of_depth(url, depth=2, del_www=true, clear_dom=true)
  res = nil
  if url
    url = url.to_s
    if url.is_a?(String) and (url.size>0)
      if clear_dom
        res = get_base_domain(url, nil, del_www)
      else
        res = url
      end
      i = res.size
      d = 0
      #p res
      while (i>0) and (d<depth)
        i -= 1
        d += 1 if (res[i]=='.')
      end
      #p [d, i, res[i]]
      if (d>0) and (i>=0) and (res[i]=='.')
        res = res[i+1..-1]
      end
    end
  end
  res
end

#url = 'www.google.com'
#dom = get_base_domain(url)
#p dom
#zone = get_doman_of_depth(dom, 1, false, false)
#p zone
#Kernel.exit!

class MyDnsServer < Async::DNS::Server
  def initialize(*args)
    super(*args)
    @upstream ||= Async::DNS::Resolver.default
    #@resolver ||= Async::DNS::System.resolver
    @resolver1 ||= Async::DNS::Resolver.new(
      Async::DNS::Endpoint.for('1.1.1.1')
    )

    @resolver2 ||= Async::DNS::Resolver.new(
      #Async::DNS::Endpoint.for('176.59.223.158')
      Async::DNS::Endpoint.for('176.59.223.159')
    )
    #resolver.addresses_for("www.google.com.")
    # => [#<Resolv::IPv4 172.217.167.100>, #<Resolv::IPv6 2404:6800:4006:809::2004>]
  end

  def get_first_ip4_from_response(response)
    res = nil
    if response.is_a?(Resolv::DNS::Message) and response.answer \
    and response.answer.is_a?(Array) and (response.answer.count>0)
      i = 0
      while (i<response.answer.count) and res.nil?
        elem = response.answer[i]
        #p elem
        #p elem.class.name
        if elem.is_a?(Array) and (elem.count>2)
          addr = elem[2]
          #p addr
          #p addr.class.name
          if addr.is_a?(Resolv::DNS::Resource::IN::A)
            addr = addr.address
            #p addr
            #p addr.class.name
            if addr.is_a?(Resolv::IPv4)
              #addr = addr.address
              #p addr
              res = addr
            end
          end
        end
        i += 1
      end
    end
    res
  end

  def get_addr_from_resolver(transaction, resolver)
    #res = nil
    response = transaction.passthrough(resolver)
    #p '-->RESOLVER: '+response.class.name+' '+response.inspect
    res = get_first_ip4_from_response(response)
    #if response.is_a?(Resolv::DNS::Message) and (response.answer.count>0)
      #p response.answer[0].class.name
      #p response.answer[0]
      #p response.answer[0].methods
      #addr = get_first_ip4(answer)
      #addr = response.answer[0][2]
      #p addr.class.name
      #p addr
      #if addr.is_a?(Resolv::IPv4)
        #addr = addr.address
        #p addr
        #res = addr
      #end
    #end
    #p res.methods
    res
  end

  LocalCache = {}

  YtHosts = [
    ['sn-uxaxufvg', '176.59.223',   11,  1,  6],
    ['sn-n8v7znly', '173.194.178',  210, 13, 0],
    ['sn-n8v7kn7l', '173.194.163',  210, 15, 0],
    ['sn-5hne6n6l', '74.125.8',     165, 5, 0],
    ['sn-5hnekn7z', '74.125.100',   101, 4, 0],
    ['sn-oj5hn5-5', '74.125.100',   160, 4, 0],
    ['sn-n8v7snl7', '173.194.151',  18, 16, 0],
    ['sn-n8v7kn7k', '173.194.177',  18, 3, 0],
    ['sn-n8v7znsd', '173.194.181',  82, 9, 0],
    ['sn-n8v7znsr', '173.194.181',  210, 11, 0],
    ['sn-n8v7kn7s', '173.194.176',  18, 14, 0],
    ['sn-n8v7kn7d', '173.194.176',  210, 12, 0],
    ['sn-5hne6nzy', '172.217.132',  165, 1, 0],
    ['sn-n8v7kn76', '173.194.176',  146, 10, 0],
    ['sn-n8v7znlk', '173.194.178',  82, 13, 0],
    ['sn-5hnednss', '172.217.132',  197, 4, 0],
    ['sn-n8v7znlr', '173.194.178',  146, 5, 0],
    ['sn-5hne6nzk', '172.217.132',  133, 2, 0],
    ['sn-n8v7kn7e', '173.194.163',  146, 15, 0],
    ['sn-n8v7knel', '173.194.180',  82, 6, 0],
    ['sn-n8v7kne6', '74.125.110' ,  8, 15, 0],
    ['sn-n8v7knes', '173.194.180',  146, 9, 0],
    ['sn-n8v7kn7z', '173.194.176',  82, 7, 0],
    ['sn-5hne6nsk', '172.217.132',  37, 5, 0],
    ['sn-n8v7zns6', '173.194.181',  18, 16, 0],
    ['sn-aj5goc-5', '74.125.111' ,  128, 5, 0],
    ['sn-4g5ednse', '173.194.188',  37, 5, 0],
    ['sn-5goeen7y', '74.125.110' ,  133, 3, 0],
    ['sn-5go7yner', '74.125.110' ,  165, 3, 0],
    ['sn-aj5go5-5', '173.194.151',  64, 1, 0],
    ['sn-4g5e6nze', '173.194.187',  197, 4, 0],
    ['sn-4g5lznl7', '74.125.163' ,  165, 1, 0]]

  def calc_addr(ind, num=nil)
    rec = YtHosts[ind]
    num ||= rec[3]
    addr = rec[1]+'.'+(rec[2]+num).to_s
  end

  def rand_ip_addr()
    ind = rand(YtHosts.size)
    addr = calc_addr(ind)
  end

  def get_addr_by_suffix(suffix, num)
    addr = nil
    ind = 0
    while (ind<YtHosts.size) and (YtHosts[ind][0]!=suffix)
      ind += 1
    end
    addr = calc_addr(ind, num) if ind<YtHosts.size
    addr
  end

  $last_suffix = nil
  $last_time = nil

  def process(name, resource_class, transaction)
    title = $1
    #if resource_class==Resolv::DNS::Resource::IN::A or resource_class==Resolv::DNS::Resource::IN::HTTPS
    if (name and (not resource_class==Resolv::DNS::Resource::IN::AAAA) \
    and (not resource_class==Resolv::DNS::Resource::Type12_Class1) \
    and (not resource_class==Resolv::DNS::Resource::IN::HTTPS))
      puts('====='+Time.now.strftime('%H:%M:%S')+' ['+name.to_s+'] '+resource_class.to_s)
      addr = LocalCache[name]
      tabled = false
      #if true #external_domain?(name)
      if addr
        puts(' cached addr='+addr.to_s+' ('+name+')')
      else
        #p '00.1'
        domain2 = get_doman_of_depth(name, 2)
        #p '00.2'
        if domain2=='googlevideo.com'
          p '***YT-VIDEO!'
          if name=='manifest.googlevideo.com'
            #'108.177.14.190' 64.233.164.91 74.125.205.190 64.233.162.136 142.250.150.91 209.85.233.91
            addr = '209.85.233.91'
            tabled = true
            #addr = get_addr_from_resolver(transaction, @resolver1)
          elsif (name[0,2]=='rr') #and false
            num = name[2,3]
            #p num
            #num = num[0,1] if num[1]=='-'
            num.gsub!('-','')
            #p num
            #tail = name[6..-1]
            suffix = name[5+num.size, 11]
            num = num.to_i
            puts '  suffix='+suffix.inspect+'  num='+num.inspect
            addr = get_addr_by_suffix(suffix, num)

            if addr and ($last_suffix==suffix) and (not $last_time.nil?) and ((Time.now.to_i-$last_time)<=10)
              addr2 = rand_ip_addr()
              if addr2 != addr
                addr = addr2
              else
                addr = rand_ip_addr()
              end
              puts 'Rand Table IP: '+addr
            end

            if suffix=='sn-uxaxufvg'
              #176.59.223.12 (rr1---sn-uxaxufvg0-n8me.googlevideo.com
              #176.59.223.13 (rr2---sn-uxaxufvg0-n8me.googlevideo.com
              #176.59.223.14 (rr3---sn-uxaxufvg0-n8me.googlevideo.com
              #176.59.223.15 (rr4---sn-uxaxufvg0-n8me.googlevideo.com
              #176.59.223.17 (rr6---sn-uxaxufvg0-n8me.googlevideo.com
              addr = '176.59.223.'+(11+num).to_s
            elsif suffix=='sn-n8v7znly'
              #173.194.178.223 (rr13---sn-n8v7znly.googlevideo.com)
              addr = '173.194.178.'+(210+num).to_s
            elsif suffix=='sn-n8v7kn7l'
              #173.194.163.225 (rr15---sn-n8v7kn7l.googlevideo.com
              addr = '173.194.163.'+(210+num).to_s
            elsif suffix=='sn-5hne6n6l'
              #74.125.8.170 (rr5---sn-5hne6n6l.googlevideo.com
              addr = '74.125.8.'+(165+num).to_s
            elsif suffix=='sn-5hnekn7z'
              #74.125.100.105 (rr4---sn-5hnekn7z.googlevideo.com
              addr = '74.125.100.'+(101+num).to_s
            elsif suffix=='sn-oj5hn5-5'
              #74.125.100.164 (rr4---sn-oj5hn5-5v.googlevideo.com
              addr = '74.125.100.'+(160+num).to_s
            elsif suffix=='sn-n8v7snl7'
              #173.194.151.34 (rr16---sn-n8v7snl7.googlevideo.com
              addr = '173.194.151.'+(18+num).to_s
            elsif suffix=='sn-n8v7kn7k'
              #173.194.177.21 (rr3---sn-n8v7kn7k.googlevideo.com)
              addr = '173.194.177.'+(18+num).to_s
            elsif suffix=='sn-n8v7znsd'
              #173.194.181.91 (rr9---sn-n8v7znsd.googlevideo.com
              addr = '173.194.181.'+(82+num).to_s
            elsif suffix=='sn-n8v7znsr'
              #173.194.181.221 (rr11---sn-n8v7znsr.googlevideo.com
              addr = '173.194.181.'+(210+num).to_s
            elsif suffix=='sn-n8v7kn7s'
              #173.194.176.32 (rr14---sn-n8v7kn7s.googlevideo.com
              addr = '173.194.176.'+(18+num).to_s
            elsif suffix=='sn-n8v7kn7d'
              #173.194.176.222 (rr12---sn-n8v7kn7d.googlevideo.com
              addr = '173.194.176.'+(210+num).to_s
            elsif suffix=='sn-5hne6nzy'
              #172.217.132.166 (rr1---sn-5hne6nzy.googlevideo.com
              addr = '172.217.132.'+(165+num).to_s
            elsif suffix=='sn-n8v7kn76'
              #173.194.176.156 (rr10---sn-n8v7kn76.googlevideo.com
              addr = '173.194.176.'+(146+num).to_s
            elsif suffix=='sn-n8v7znlk'
              #173.194.178.95 (rr13---sn-n8v7znlk.googlevideo.com
              addr = '173.194.178.'+(82+num).to_s
            elsif suffix=='sn-5hnednss'
              #172.217.132.201 (rr4---sn-5hnednss.googlevideo.com
              addr = '172.217.132.'+(197+num).to_s
            elsif suffix=='sn-n8v7znlr'
              #173.194.178.151 (rr5---sn-n8v7znlr.googlevideo.com
              addr = '173.194.178.'+(146+num).to_s
            elsif suffix=='sn-5hne6nzk'
              #172.217.132.135 (rr2---sn-5hne6nzk.googlevideo.com
              addr = '172.217.132.'+(133+num).to_s
            elsif suffix=='sn-n8v7kn7e'
              #173.194.163.161 (rr15---sn-n8v7kn7e.googlevideo.com
              addr = '173.194.163.'+(146+num).to_s
            elsif suffix=='sn-n8v7knel'
              #173.194.180.88 (rr6---sn-n8v7knel.googlevideo.com
              addr = '173.194.180.'+(82+num).to_s
            elsif suffix=='sn-n8v7kne6'
              #74.125.110.223 (rr15---sn-n8v7kne6.googlevideo.com
              addr = '74.125.110.'+(8+num).to_s
            elsif suffix=='sn-n8v7knes'
              #173.194.180.155 (rr9---sn-n8v7knes.googlevideo.com
              addr = '173.194.180.'+(146+num).to_s
            elsif suffix=='sn-n8v7kn7z'
              #173.194.176.89 (rr7---sn-n8v7kn7z.googlevideo.com
              addr = '173.194.176.'+(82+num).to_s
            elsif suffix=='sn-5hne6nsk'
              #172.217.132.42 (rr5---sn-5hne6nsk.googlevideo.com
              addr = '172.217.132.'+(37+num).to_s
            elsif suffix=='sn-n8v7zns6'
              #173.194.181.34 (rr16---sn-n8v7zns6.googlevideo.com
              addr = '173.194.181.'+(18+num).to_s
            elsif suffix=='sn-aj5goc-5'
              #74.125.111.133 (rr5---sn-aj5goc-5x.googlevideo.com
              addr = '74.125.111.'+(128+num).to_s
            elsif suffix=='sn-4g5ednse'
              #173.194.188.42 (rr5---sn-4g5ednse.googlevideo.com
              addr = '173.194.188.'+(37+num).to_s
            elsif suffix=='sn-5goeen7y'
              #74.125.110.136 (rr3---sn-5goeen7y.googlevideo.com
              addr = '74.125.110.'+(133+num).to_s
            elsif suffix=='sn-5go7yner'
              #74.125.110.168 (rr3---sn-5go7yner.googlevideo.com
              addr = '74.125.110.'+(165+num).to_s
            elsif suffix=='sn-aj5go5-5'
              #173.194.151.65 (rr1---sn-aj5go5-53.googlevideo.com
              addr = '173.194.151.'+(64+num).to_s
            elsif suffix=='sn-4g5e6nze'
              #173.194.187.201 (rr4---sn-4g5e6nze.googlevideo.com
              addr = '173.194.187.'+(197+num).to_s
            elsif suffix=='sn-4g5lznl7'
              #74.125.163.166 (rr1---sn-4g5lznl7.googlevideo.com
              addr = '74.125.163.'+(165+num).to_s
            end
            if addr
              tabled = true
            else
              puts '  Unknown suffix. Resolving1..'
              addr = get_addr_from_resolver(transaction, @resolver1)
            end
            $last_suffix = suffix
            $last_time = Time.now.to_i
          else
            puts '  Unknown prefix. Resolving1..'
            addr = get_addr_from_resolver(transaction, @resolver1)
          end
        elsif name=='openpgpkey.archlinux.org'
          addr = '127.0.0.1'
          tabled = true
        elsif domain_in_list?(domain2, EXTERNAL_LIST)
          p '+++EXTERNAL!'
          addr = get_addr_from_resolver(transaction, @resolver1)
        else
          zone = get_doman_of_depth(domain2, 1, false, false)
          #p ' zone='+zone.inspect
          #p domain_in_list?(domain2, INTERNAL_LIST)
          if zone=='arpa'
            addr = nil
          else
            if ((zone=='ru') or (zone=='su') or domain_in_list?(domain2, INTERNAL_LIST))
              p '>>>INTERNAL!'
              addr = get_addr_from_resolver(transaction, @resolver2)
            else
              p '+++EXTERNAL OTHER!'
              addr = get_addr_from_resolver(transaction, @resolver1)
            end
          end
        end
        #p '-->UPSREAM!'
        #transaction.passthrough!(self.upstream)
        #res = transaction.passthrough!(@resolver2)
        #response = transaction.passthrough(@resolver2, name, resource_class)
        if addr
          addr_s = addr.to_s
          if tabled
            puts(' tabled addr='+addr_s+' ('+name+')')
          else
            LocalCache[name] = addr_s
            puts(' resolved addr='+addr_s+' ('+name+')')
          end
        end
      end

      if addr
        #p '111 addr='+addr.inspect
        transaction.respond!(addr)
        #p '222'
      else
        transaction.fail!(:ServFail)
      end

      #response = transaction.passthrough(@resolver2)
      #p '-->RESOLVER2: '+response.class.name+' '+response.inspect
      #if response.is_a?(Resolv::DNS::Message) and (response.answer.count>0)
      #  p response.answer[0].class.name
      #  p response.answer[0]
      #  p response.answer[0].methods
      #  addr = response.answer[0][2]
      #  p addr.class.name
      #  p addr
      #  if addr.is_a?(Resolv::IPv4)
      #    addr = addr.address
      #    p addr
      #    transaction.respond!(addr)
      #  else
      #    transaction.fail!(:ServFail)
      #  end
        #yield response if block_given?
        # Recursion is available and is being used:
        # See issue #26 for more details.
        #if @response
          #@response.ra = 1
          #@response.merge!(response)
        #end
      #else
      #  transaction.fail!(:ServFail)
      #end
      #p res.methods
    else
      #transaction.passthrough!(self.upstream)
      #transaction.passthrough!(self.resolver)
      #p '--x|IPv6 FAIL!'
      transaction.fail!(:NXDomain)
    end
  end
end

#p Async::DNS::System::Socket.ip_address_list
#p Async::DNS.socket.ip_address_list

#endpoint = Async::DNS::Endpoint.for('localhost', port: 5300)
endpoint = Async::DNS::Endpoint.for('127.0.0.1', port: 53)
#p endpoint
#p endpoint.methods
server = MyDnsServer.new(endpoint)
#p '------'
#p server.ip_address_list

puts 'Run server..'
Thread.new do
  server.run
end

puts 'Press <Enter> to quit.'
str = gets()

puts 'Stop server..'
#p server.methods

#Async do
#  endpoint = Async::DNS::Server.default_endpoint(5300)
#  MyDnsServer.new(endpoint).run
#end

#Then to test you could use dig like so:
#dig @localhost -p 5300 google.com


