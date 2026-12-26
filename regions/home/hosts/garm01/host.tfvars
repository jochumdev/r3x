host = "garm01"

config = {
  "security.nesting" = "true"
}

devices = [
  {
    name = "eth0"
    type = "nic"
    properties = {
      network        = "incusbr0"
      "ipv4.address" = "10.90.190.82"
    }
  }
]
