{
  adminOnly = [
    "tofu"
    "talos"
    "sealed-secrets"
    "authentik"
    "keycloak"
  ];

  admins = {
    luuk = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHnm7ME9L/KuEGbSbzPJ4uVgsNl579UCCtXAIlWNYq7x";
    ruben = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDCa+5whrcPG6CADGU4PcTO+X15TwoDaEg9K/GCskGlM";
    victor = "age1zr2rw7z4p2gpt58gkhz6kx3nuvyhz76lgl334kcr56sc26czwstq4xhsh0";
    jan = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKKxoQSxfYqf9ITN8Fhckk8WbY4dwtBAXOhC9jxihJvq";
    lars = "age1pq1q9qjmddjvrh2yyt6y4n5la9lncsu5784wmwn027k4z46lpd4w4y5anx9973qcexl9qz45stxf8ev6s8y56gkg90uask8jgegh4n3jf2h9l7q3jkengcd78zau4ght8n6k6ay2g27dsqcx4ykgtt6788scuh29203zy765g6gpv9mw525t4q283ya4x49a3zz9u3yug09kx86nf6dvnxpfc9kkft6hvukszn75a8utd9rx3yxwj6zs2vrpw495w4d032psz58mfxry96y236d0229svs2l74x2zyfwe7xf3f92zj7yxh2889fcu2gg5sndemsrvjv7gq7zzz6gwae5rkjklc2fr5suak8twum7fq8ztqegt32xyx3lfnyz3qjarmx22mezs2ye88rg2hmpupchcz63x0jefr9ktjep3gzvygl5kkfq70rgk25wwveqaz7t2vwhv6m7s6steaev8uua9299z2qvjm3njjxn0mwgp0vq6u43agftmr5uyk3he32kl9zwxr9369mj67y89kq2f0jy3uu7wa9t9su5c6eehdxqd4qvvr9kclfgmqekrv3e6tse58lq6vkszkws4vjvte255dnzead4rg2qk8h89p2qgcm2zm3n27w9tfyzulvwz95909kjra84p6mv80nfq0nmay2z2y4gx0uyfkqkuv99v9ss8ra5vyc46hjxmg8d8f9s6dyavqy2ht6tzcz92kps3hulvcwsctt07jrtpvyc4eht05hw3yd4vza0e7pf7nsfv4lxk95sykpxlru4fynf4rek58vwyzku98u2evwrjmuhcy3znccjmq0xgsar54sk6q5sark03rgftnamghq9gumpwzfjsn3hsycsprtfwyx6q63rajjneler9r3d3c89v45fxw20z9nxveunst3x9jggn86m3rwqaz4ekzrvjvujavhv9tl2gjas7v43ukr2e2kvvmtzkc95zqmu7d9dpxnsq4u2fdgxu6hjk2t20u40mmgkenppgestp2hvnpxml6ff0uzvfljrffktgrfzq9xxwyuhek652xezw7rrjkpyg9cqucerjtxrldqprgdzx5tljay0tpe90hnjqccdtkf6clrqzykkyuzfhqmnvrlqujc7zr2zu6semtfuzlc0zkwkrv46hxa8dyyf56s3jn6xnn5g49un2qnc4tfgvacewvg2n4pcypeyefst4dv58ez05x99jc29j9q0sdgd4qvt07rhvj4vuzj9d8jtv599a2qt75xy5pvyyfctvvtxa4ttaf8dmcpa2w5zqwvnnu8jxgm34axkyn2mdpjsm6wv3a6z925vpfk7jpqc3r3qfuxsnjl3gt9cg372jgrylxxv2yc9y32z65j46fgyvcvj3g2r7h22evqdrx9zxjy4dspm689vch8v4ut2648d3erlrjzycvrpg66c7uywymkcet7jkvkyp64sp4kwvzsgshzuwyc4nepx5neswsntq20zn9qgq3va46sqrv34hwnjwz7lp2ske9ezhemk5r2fdnskecscvmpnvp3vxsks4a38yka4rs7t35v7w3fnh36tfk6h0m40wlksecgfxseffqe35tfxaqngv2k2q0mfpwwnfy6s2ctfvmpdjhfmj8tuv2y09pelll3f09jg4l5sdt02s3jfdu48fsrfep2s5kfsx6wqfs30t5jdmak4mrsc04n82jtf2jt73eum5efe65y9xer82xearz0geqk38gt0jvyvptaqfl484eumwpjtwyj09rfzzmyq4je0gy408uevm5x43xnjt86f9q4fcy8pmekygqr0sa5pt2glz53xmdkgf76ht3as0rg6t6f0xnl0v22z4tv9a537ffayrzc9e9r4cy7c25hx4p0df5vsq0ghgagjx0vfdx294qsse8flhurky2jaqwudq29p7dj";
  };

  hosts = {
    pcgewisinfo = {
      key = "age1hde6y6ee9g0pnvgdluxjj6xq4plrsdq8f7mf4yv6xn465ucpw3hq47heg0";
      adminReadable = true;
    };
    pcgewisa = {
      key = "age1yr0lfetlnev2j8298ra4u3yc38amrrnasu97eh36gtuamadpwyrqwhyryv";
      adminReadable = true;
    };
    pcgewisb = {
      key = "age132p2xyv4zax3r3agtzdf5qnd0duzdyytk22gr6sejsh9hek2hynsz3alda";
      adminReadable = true;
    };
    pcgewisc = {
      key = "age1q4lkanpv39xp36w0symj2uulgpr924ghvl56j0rnnphcz7qxr32spk9lkc";
      adminReadable = true;
    };
    pcgewisd = {
      key = "age1xjny3erjq38f8p0yu29ag6dsgpk9y4wduhahqv3vf2uapa60gs3qxm3e06";
      adminReadable = true;
    };

    s3-01 = {
      key = "age1r9nz065avdtvrx2rqyq5lztf53dw8ds0uvkxkuw2zgvkqqx5e9js347zqu";
    };

    xo-01 = {
      key = "age154t6azq6hujqpcyd67r8g8gu0zav7h2gkupvt0cuhtumnq8rccaqrzms3a";
    };
  };
}
