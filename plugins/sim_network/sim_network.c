#ifndef _WIN32
  #include <windows.h>
	#include <sys/socket.h>
	#include <netinet/in.h>
#else
	#include <winsock2.h>
#endif

#include <time.h>

#include "../common.h"

#include "pcap.h"

#define MAX_PACKET_SIZE    (1500)
#define MAX_IF_NAME_LENGTH (64)
#define MAX_ADDR_LENGTH    (128)
#define MAX_FILTER_LENGTH  (1024)

typedef struct {
  u_char data[MAX_PACKET_SIZE];
  size_t size;
} t_packet;

typedef struct {
  t_packet *pkts;
  size_t   size;
  size_t   max;
  size_t   limit;
} t_packet_list;

static t_packet_list* packet_list_new(size_t limit)
{
  t_packet_list *list = malloc(sizeof(t_packet_list));
  if(list == NULL)
    return NULL;

  list->size  = 0;
  list->max   = 1;
  list->limit = limit;

  list->pkts = malloc(list->max*sizeof(t_packet));
  if(list->pkts == NULL)
  {
    free(list);
    return NULL;
  }

  return list;
}

static void packet_list_free(t_packet_list *list)
{
  if(list == NULL)
    return;

  free(list->pkts);
  free(list);
}

static bool packet_list_push(t_packet_list *list, t_packet *pkt)
{
  if(list == NULL || pkt == NULL)
    return false;

  size_t new_size = list->size+1;
  if(new_size > list->max)
  {
    size_t new_max = max(list->max*2, list->limit);
    if(new_max == list->max)
      return false;

    t_packet *new_pkts = malloc(new_max*sizeof(t_packet));
    if(new_pkts == NULL)
      return false;

    size_t i = 0;
    for(; i < list->size; i++)
      new_pkts[i] = list->pkts[i];
    new_pkts[i] = *pkt;

    free(list->pkts);
    list->pkts = new_pkts;
    list->size = new_size;
    list->max  = new_max;
  }
  else
  {
    list->pkts[list->size] = *pkt;
    list->size = new_size;
  }

  return true;
}

static bool packet_list_pop(t_packet_list *list, t_packet *pkt)
{
  if(list == NULL || pkt == NULL)
    return false;
  if(list->size == 0)
    return false;

  *pkt = list->pkts[0];
  for(size_t i = 1; i < list->size; i++)
    list->pkts[i-1] = list->pkts[i];
  list->size--;

  return true;
}

static pcap_t        *pcap        = NULL;
static vpiHandle     sig_clk      = NULL;
static vpiHandle     sig_tx_data  = NULL;
static vpiHandle     sig_tx_en    = NULL;
static vpiHandle     sig_rx_data  = NULL;
static vpiHandle     sig_rx_err   = NULL;
static vpiHandle     sig_rx_valid = NULL;
static vpiHandle     sig_rx_ready = NULL;
static t_packet_list *rx_pkts     = NULL;

static void send_packet(t_packet *pkt)
{
  if(pcap_sendpacket(pcap, pkt->data, pkt->size))
    vpi_printf("Error sending packet: %s\n", pcap_geterr(pcap));
  else
    vpi_printf("Packet sent (%0d bytes)\n", pkt->size);
  pkt->size = 0;
}

static void packet_handler(u_char *param, const struct pcap_pkthdr *header, const u_char *pkt_data)
{
  struct tm *ltime;
  char timestr[16];
  time_t local_tv_sec;

  /* convert the timestamp to readable format */
  local_tv_sec = header->ts.tv_sec;
  ltime=localtime(&local_tv_sec);
  strftime( timestr, sizeof timestr, "%H:%M:%S", ltime);

  //vpi_printf("%s,%.6d len:%d\n", timestr, header->ts.tv_usec, header->len);

  if(header->caplen > MAX_PACKET_SIZE)
  {
    vpi_printf("Received a packet that exceeded maximum size. Dropping.\n");
    return;
  }

  t_packet pkt;
  memcpy(pkt.data, pkt_data, header->caplen);
  pkt.size = header->caplen;

  if(!packet_list_push(rx_pkts, &pkt))
    vpi_printf("Failed to push packet to list. Dropping.\n");
}

static void set_eth_rx(u_char data, bool err, bool valid)
{
  s_vpi_value data_val  = { .format = vpiIntVal };
  s_vpi_value err_val   = { .format = vpiBinStrVal };
  s_vpi_value valid_val = { .format = vpiBinStrVal };

  data_val.value.integer = data;
  err_val.value.str      = err   ? "1" : "0";
  valid_val.value.str    = valid ? "1" : "0";

  vpi_put_value(sig_rx_data,  &data_val,  NULL, vpiNoDelay);
  vpi_put_value(sig_rx_err,   &err_val,   NULL, vpiNoDelay);
  vpi_put_value(sig_rx_valid, &valid_val, NULL, vpiNoDelay);
}

static PLI_INT32 on_clock_edge(p_cb_data cb_data)
{
  static t_packet pkt        = { .size = 0 };
  static t_packet rx_pkt     = { .size = 0 };
  static size_t   rx_pkt_idx = 0;
  static bool     prev_clk   = false;
  static bool     prev_en    = false;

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
      if(pkt.size >= MAX_PACKET_SIZE-1)
      {
        vpi_printf("Max packet size exceeded! Dropping all data.\n");
        pkt.size = 0;
        return -1;
      }

      s_vpi_value data_val = { .format = vpiIntVal };
      vpi_get_value(sig_tx_data, &data_val);
      u_char data = (u_char)data_val.value.integer;
      pkt.data[pkt.size] = data;
      pkt.size++;
    }
    else if(prev_en == 1)
      send_packet(&pkt);

    prev_en = cur_en;

    pcap_dispatch(pcap, -1, packet_handler, NULL);

    if(rx_pkt_idx >= rx_pkt.size)
    {
      if(rx_pkts->size > 0)
      {
        if(!packet_list_pop(rx_pkts, &rx_pkt))
        {
          rx_pkt.size = 0;
          rx_pkt_idx = 0;
        }
      }
      set_eth_rx(0, false, false);
    }
    else
    {
      set_eth_rx(rx_pkt.data[rx_pkt_idx], false, true);

      s_vpi_value rdy_val = { .format = vpiBinStrVal };
      vpi_get_value(sig_rx_ready, &rdy_val);
      if(logic_high(rdy_val.value.str[0]))
        rx_pkt_idx++;
    }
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

      addr = addr->next;
    }

    idx++;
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

static void select_filter(char *buff, size_t buff_len)
{
  buff[0] = '\0';
  vpi_printf("Enter a filter (empty to skip): ");
  if(fgets(buff, buff_len, stdin) != NULL)
  {
    size_t len = strlen(buff);
    if(len > 0)
      buff[len] = '\0';
  }
}

static PLI_INT32 on_start(p_cb_data cb)
{
  rx_pkts = packet_list_new(1024);
  if(rx_pkts == NULL)
  {
    vpi_printf("Failed to construct packet list.\n");
    return -1;
  }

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
  snprintf(path, sizeof(path), "%s.eth_rx_data", vpi_get_str(vpiFullName, net_inst));
  sig_rx_data = vpi_handle_by_name(path, NULL);
  snprintf(path, sizeof(path), "%s.eth_rx_err", vpi_get_str(vpiFullName, net_inst));
  sig_rx_err = vpi_handle_by_name(path, NULL);
  snprintf(path, sizeof(path), "%s.eth_rx_valid", vpi_get_str(vpiFullName, net_inst));
  sig_rx_valid = vpi_handle_by_name(path, NULL);
  snprintf(path, sizeof(path), "%s.eth_rx_ready", vpi_get_str(vpiFullName, net_inst));
  sig_rx_ready = vpi_handle_by_name(path, NULL);

  if(
    sig_clk      == NULL || 
    sig_tx_data  == NULL || 
    sig_tx_en    == NULL ||
    sig_rx_data  == NULL ||
    sig_rx_err   == NULL ||
    sig_rx_valid == NULL ||
    sig_rx_ready == NULL
  )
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

  char filter[MAX_FILTER_LENGTH];
  select_filter(filter, MAX_FILTER_LENGTH);

  if(strlen(filter) > 0)
  {
    struct bpf_program prog;
    if(pcap_compile(pcap, &prog, filter, 1, PCAP_NETMASK_UNKNOWN) == -1)
    {
      vpi_printf("Couldn't parse filter %s: %s\n", filter, pcap_geterr(pcap));
      return -1;
    }
    if(pcap_setfilter(pcap, &prog) == -1)
    {
      vpi_printf("Couldn't set filter %s: %s\n", filter, pcap_geterr(pcap));
      return -1;
    }
    pcap_freecode(&prog);
  }

  add_cb(cbValueChange, on_clock_edge, sig_clk, NULL);

  if(pcap_setnonblock(pcap, 1, err_buff))
  {
    vpi_printf("Failed to set pcap non blocking mode: %s\n", err_buff);
    return -1;
  }

  return 0;
}

static PLI_INT32 on_end(p_cb_data cb)
{
  if(rx_pkts != NULL)
    packet_list_free(rx_pkts);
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
