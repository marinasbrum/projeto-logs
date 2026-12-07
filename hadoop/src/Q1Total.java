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
 * Q1 — quantidade total de acessos.
 *
 * Map: cada linha válida emite ("total", 1). O cabeçalho é ignorado.
 * Combiner + Reduce: SomaReducer soma tudo numa única chave.
 * Saída: uma linha "total,N".
 *
 * Uso: hadoop jar logs-mr.jar Q1Total [-D prop=valor ...] <entrada> <saida>
 */
public class Q1Total extends Configured implements Tool {

    public static class TotalMapper extends Mapper<LongWritable, Text, Text, LongWritable> {
        private static final Text CHAVE = new Text("total");
        private static final LongWritable UM = new LongWritable(1);

        @Override
        protected void map(LongWritable offset, Text linha, Context ctx)
                throws IOException, InterruptedException {
            String[] c = linha.toString().split(",", -1);
            // Campos: timestamp, ip, recurso, status, bytes
            if (c.length != 5 || c[0].equals("timestamp")) {   // cabeçalho ou linha inválida
                ctx.getCounter("Logs", "LINHAS_IGNORADAS").increment(1);
                return;
            }
            ctx.write(CHAVE, UM);
        }
    }

    @Override
    public int run(String[] args) throws Exception {
        if (args.length != 2) {
            System.err.println("Uso: Q1Total <entrada> <saida>");
            return 2;
        }
        Configuration conf = getConf();
        conf.set("mapreduce.output.textoutputformat.separator", ",");   // saída "chave,valor"

        Job job = Job.getInstance(conf, "Q1 - total de acessos");
        job.setJarByClass(Q1Total.class);
        job.setMapperClass(TotalMapper.class);
        job.setCombinerClass(SomaReducer.class);
        job.setReducerClass(SomaReducer.class);
        job.setOutputKeyClass(Text.class);
        job.setOutputValueClass(LongWritable.class);
        FileInputFormat.addInputPath(job, new Path(args[0]));
        FileOutputFormat.setOutputPath(job, new Path(args[1]));
        return job.waitForCompletion(true) ? 0 : 1;
    }

    public static void main(String[] args) throws Exception {
        System.exit(ToolRunner.run(new Configuration(), new Q1Total(), args));
    }
}
