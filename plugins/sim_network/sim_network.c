#include "../common.h"

#include "pcap.h"

#define MAX_PACKET_SIZE (1500)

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

  char err_buff[PCAP_ERRBUF_SIZE];
  pcap = pcap_open_live("\\Device\\NPF_{658F6B0E-98A5-4FFD-B32E-5C941B215DC3}", 65536, 0, 1000, err_buff);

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

  return 0;
}

static void entry(void)
{
  add_cb(cbStartOfSimulation, on_start, NULL, NULL);
  add_cb(cbEndOfSimulation,   on_end,   NULL, NULL);
}

void (*vlog_startup_routines[])(void) = { entry, NULL };
