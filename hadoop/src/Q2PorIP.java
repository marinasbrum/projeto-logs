import java.io.IOException;

import org.apache.hadoop.conf.Configuration;
import org.apache.hadoop.conf.Configured;
import org.apache.hadoop.fs.Path;
import org.apache.hadoop.io.LongWritable;
import org.apache.hadoop.io.Text;
import org.apache.hadoop.mapreduce.Job;
import org.apache.hadoop.mapreduce.Mapper;
import org.apache.hadoop.mapreduce.lib.input.FileInputFormat;
import org.apache.hadoop.mapreduce.lib.output.FileOutputFormat;
import org.apache.hadoop.util.Tool;
import org.apache.hadoop.util.ToolRunner;

/**
 * Q2 — quantidade de acessos por IP (é um WordCount sobre o campo IP).
 *
 * Map: cada linha válida emite (IP, 1), como pede o enunciado.
 * Combiner: SomaReducer soma localmente em cada map (menos dados no shuffle).
 * Shuffle: o Hadoop agrupa e ordena os pares por IP.
 * Reduce: SomaReducer soma as contagens de cada IP.
 * Saída: linhas "IP,quantidade", em ordem lexicográfica de IP.
 *
 * Uso: hadoop jar logs-mr.jar Q2PorIP [-D prop=valor ...] <entrada> <saida>
 */
public class Q2PorIP extends Configured implements Tool {

    public static class IPMapper extends Mapper<LongWritable, Text, Text, LongWritable> {
        private static final LongWritable UM = new LongWritable(1);
        private final Text ip = new Text();

        @Override
        protected void map(LongWritable offset, Text linha, Context ctx)
                throws IOException, InterruptedException {
            String[] c = linha.toString().split(",", -1);
            // Campos: timestamp, ip, recurso, status, bytes
            if (c.length != 5 || c[0].equals("timestamp")) {   // cabeçalho ou linha inválida
                ctx.getCounter("Logs", "LINHAS_IGNORADAS").increment(1);
                return;
            }
            ip.set(c[1].trim());
            ctx.write(ip, UM);                                  // (IP, 1)
        }
    }

    @Override
    public int run(String[] args) throws Exception {
        if (args.length != 2) {
            System.err.println("Uso: Q2PorIP <entrada> <saida>");
            return 2;
        }
        Configuration conf = getConf();
        conf.set("mapreduce.output.textoutputformat.separator", ",");   // saída "chave,valor"

        Job job = Job.getInstance(conf, "Q2 - acessos por IP");
        job.setJarByClass(Q2PorIP.class);
        job.setMapperClass(IPMapper.class);
        job.setCombinerClass(SomaReducer.class);
        job.setReducerClass(SomaReducer.class);
        job.setOutputKeyClass(Text.class);
        job.setOutputValueClass(LongWritable.class);
        FileInputFormat.addInputPath(job, new Path(args[0]));
        FileOutputFormat.setOutputPath(job, new Path(args[1]));
        return job.waitForCompletion(true) ? 0 : 1;
    }

    public static void main(String[] args) throws Exception {
        System.exit(ToolRunner.run(new Configuration(), new Q2PorIP(), args));
    }
}
