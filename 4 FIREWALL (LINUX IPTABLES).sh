# Protection brute force SSH
iptables -A INPUT -p tcp --dport 22 -m recent --set
iptables -A INPUT -p tcp --dport 22 -m recent --update --seconds 60 --hitcount 10 -j DROP

# Blocage IP manuel
iptables -A INPUT -s 192.168.1.100 -j DROP

# Sauvegarde règles
iptables-save > /etc/iptables.rules
