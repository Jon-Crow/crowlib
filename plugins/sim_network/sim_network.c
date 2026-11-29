#ifndef _WIN32
	#include <sys/socket.h>
	#include <netinet/in.h>
#else
	#include <winsock2.h>
#endif

#include "../common.h"

#include "pcap.h"

#define MAX_PACKET_SIZE    (1500)
#define MAX_IF_NAME_LENGTH (64)
#define MAX_ADDR_LENGTH    (128)

static pcap_t    *pcap       = NULL;
static vpiHandle sig_clk     = NULL;
static vpiHandle sig_tx_data = NULL;
static vpiHandle sig_tx_en   = NULL;

static u_char pkt_buff[MAX_PACKET_SIZE];
static int    pkt_idx = 0;

static void send_packet()
{
  if(pcap_sendpacket(pcap, pkt_buff, pkt_idx))
    vpi_printf("Error sending packet: %s\n", pcap_geterr(pcap));
  else
    vpi_printf("Packet sent (%0d bytes)\n", pkt_idx);
  pkt_idx = 0;
}

static PLI_INT32 on_clock_edge(p_cb_data cb_data)
{
  static bool prev_clk = false;
  static bool prev_en = false;

  s_vpi_value clk_val = { .format = vpiBinStrVal };
  vpi_get_value(cb_data->obj, &clk_val);
  bool cur_clk = logic_high(clk_val.value.str[0]);
  bool rising = cur_clk && !prev_clk;
  prev_clk = cur_clk;

  if(rising)
  {
    s_vpi_value en_val = { .format = vpiBinStrVal };
    vpi_get_value(sig_tx_en, &en_val);
    bool cur_en = logic_high(en_val.value.str[0]);

    if(cur_en)
    {
      if(pkt_idx >= MAX_PACKET_SIZE-1)
      {
        vpi_printf("Max packet size exceeded! Dropping all data.\n");
        pkt_idx = 0;
        return -1;
      }

      s_vpi_value data_val = { .format = vpiIntVal };
      vpi_get_value(sig_tx_data, &data_val);
      u_char data = (u_char)data_val.value.integer;
      pkt_buff[pkt_idx] = data;
      pkt_idx++;
    }
    else if(prev_en == 1)
      send_packet();

    prev_en = cur_en;
  }

  return 0;
}

static const char* iptos(struct sockaddr *sock_addr)
{
  static char addr[MAX_ADDR_LENGTH] = {0};
  int gni_err = 0;

  gni_err = getnameinfo(sock_addr,
                        sizeof(struct sockaddr_storage),
                        addr,
                        MAX_ADDR_LENGTH,
                        NULL,
                        0,
                        NI_NUMERICHOST);
  if (gni_err != 0)
  {
    vpi_printf("getnameinfo: %s\n", gai_strerror(gni_err));
    return "ERROR!";
  }

  return addr;
}

static int select_interface(char *dev_name)
{
  char err_buff[PCAP_ERRBUF_SIZE];
  pcap_if_t *devs;
  pcap_if_t *dev;
  WSADATA wsa_data;

  dev_name[0] = '\0';
	
  int err = WSAStartup(MAKEWORD(2,2), &wsa_data);
  if(err)
  {
    vpi_printf("WSAStartup failed: %0d\n", err);
    return -1;
  }

  if(pcap_findalldevs(&devs, err_buff) == -1)
  {
    vpi_printf("Failed to find devices: %s\n", err_buff);
    WSACleanup();
    return -1;
  }

  int idx = 0;
  dev = devs;
  while(dev)
  {
    vpi_printf("%0d - %s\n", idx, dev->name);
    vpi_printf("\tDescription: %s\n", dev->description);
    vpi_printf("\tLoopback:    %s\n", (dev->flags & PCAP_IF_LOOPBACK) ? "yes" : "no");

    pcap_addr_t *addr = dev->addresses;
    while(addr)
    {
      vpi_printf("\tAddress Family: ");
      switch(addr->addr->sa_family)
      {
        case AF_INET:
          printf("AF_INET\n");
          break;

        case AF_INET6:
          printf("AF_INET6\n");
          break;

        default:
          printf("Unknown\n");
          break;
      }
      if (addr->addr && addr->addr->sa_family > 0)
        printf("\tAddress: %s\n", iptos(addr->addr));
      if (addr->netmask && addr->netmask->sa_family > 0)
        printf("\tNetmask: %s\n", iptos(addr->netmask));
      if (addr->broadaddr && addr->broadaddr->sa_family > 0)
        printf("\tBroadcast Address: %s\n", iptos(addr->broadaddr));
      if (addr->dstaddr && addr->dstaddr->sa_family > 0)
        printf("\tDestination Address: %s\n", iptos(addr->dstaddr));

      idx++;
      addr = addr->next;
    }

    dev = dev->next;
  }
  idx--;

  int choice = -1;
  while(choice < 0 || choice >= idx)
  {
    vpi_printf("Which interface would you like to use:\n");
    int res = scanf("%d", &choice);
    if(res == EOF)
      return -1;
    if(res != 1)
      choice = -1;
    
    int c;
    while ((c = getchar()) != '\n' && c != EOF);
  }

  dev = devs;
  for(int i = 0; i < choice; i++)
    dev = dev->next;

  strcpy(dev_name, dev->name);

  pcap_freealldevs(devs);
  WSACleanup();
  return choice;
}

static PLI_INT32 on_start(p_cb_data cb)
{
  vpiHandle net_inst = find_instance_with_net(NULL, "vpi_tag_sim_network");
  if(net_inst == NULL)
  {
    vpi_printf("No sim_network instance was found.\n");
    return -1;
  }

  char path[1024];
  snprintf(path, sizeof(path), "%s.clk", vpi_get_str(vpiFullName, net_inst));
  sig_clk = vpi_handle_by_name(path, NULL);
  snprintf(path, sizeof(path), "%s.eth_tx_data", vpi_get_str(vpiFullName, net_inst));
  sig_tx_data = vpi_handle_by_name(path, NULL);
  snprintf(path, sizeof(path), "%s.eth_tx_en", vpi_get_str(vpiFullName, net_inst));
  sig_tx_en = vpi_handle_by_name(path, NULL);

  if(sig_clk == NULL || sig_tx_data == NULL || sig_tx_en == NULL)
  {
    vpi_printf("Could not find all sim_network signals.\n");
    return -1;
  }

  char dev_name[MAX_IF_NAME_LENGTH];
  int if_idx = select_interface(dev_name);
  if(if_idx < 0)
    return -1;

  vpi_printf("Using interface %0d (%s)\n", if_idx, dev_name);

  char err_buff[PCAP_ERRBUF_SIZE];
  pcap = pcap_open_live(dev_name, 65536, 0, 1000, err_buff);

  if(pcap == NULL)
  {
    vpi_printf("Failed to open pcap: %s\n", err_buff);
    return -1;
  }

  add_cb(cbValueChange, on_clock_edge, sig_clk, NULL);

  return 0;
}

static PLI_INT32 on_end(p_cb_data cb)
{
  if(pcap != NULL)
    pcap_close(pcap);

  WSACleanup();
  return 0;
}

static void entry(void)
{
  add_cb(cbStartOfSimulation, on_start, NULL, NULL);
  add_cb(cbEndOfSimulation,   on_end,   NULL, NULL);
}

void (*vlog_startup_routines[])(void) = { entry, NULL };
