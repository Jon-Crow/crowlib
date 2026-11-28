#include "../common.h"

#include "pcap.h"

static pcap_t    *pcap   = NULL;
static vpiHandle sig_clk = NULL;

static PLI_INT32 on_start(p_cb_data cb)
{
  return 0;
}

static PLI_INT32 on_end(p_cb_data cb)
{
  vpiHandle net_inst = find_instance_with_net(NULL, "vpi_tag_sim_display");
  if(net_inst == NULL)
  {
    vpi_printf("No sim_network instance was found.\n");
    return -1;
  }

  char path[1024];
  snprintf(path, sizeof(path), "%s.clk", vpi_get_str(vpiFullName, net_inst));
  sig_clk = vpi_handle_by_name(path, NULL);

  if(sig_clk == NULL)
  {
    vpi_printf("Could not find all sim_network signals.\n");
    return -1;
  }

  char err_buff[PCAP_ERRBUF_SIZE];
  pcap = pcap_open_live("", 65536, 0, 1000, err_buff);

  return 0;
}

static void entry(void)
{
  add_cb(cbStartOfSimulation, on_start, NULL, NULL);
  add_cb(cbEndOfSimulation,   on_end,   NULL, NULL);
}
